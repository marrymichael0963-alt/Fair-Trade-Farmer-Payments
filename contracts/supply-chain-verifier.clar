;; supply-chain-verifier.clar
;; Confirms harvest quantities, quality certifications, and shipping milestones from farm to buyer

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-status (err u203))
(define-constant err-already-exists (err u204))
(define-constant err-invalid-data (err u205))
(define-constant err-invalid-quantity (err u206))
(define-constant err-certification-expired (err u207))

;; Harvest status constants
(define-constant harvest-registered u1)
(define-constant harvest-certified u2)
(define-constant harvest-in-transit u3)
(define-constant harvest-delivered u4)
(define-constant harvest-verified u5)

;; Quality grade constants
(define-constant grade-premium u1)
(define-constant grade-standard u2)
(define-constant grade-basic u3)

;; Data Variables
(define-data-var harvest-nonce uint u0)
(define-data-var milestone-nonce uint u0)

;; Data Maps
(define-map harvests
    { harvest-id: uint }
    {
        farmer: principal,
        product-name: (string-utf8 128),
        quantity: uint,
        unit: (string-ascii 32),
        quality-grade: uint,
        harvest-date: uint,
        registered-at: uint,
        status: uint,
        destination: (string-utf8 256),
        buyer: (optional principal)
    }
)

(define-map quality-certifications
    { harvest-id: uint, cert-index: uint }
    {
        certifier: principal,
        cert-type: (string-ascii 64),
        cert-number: (string-ascii 128),
        issued-date: uint,
        expiry-date: uint,
        verified: bool,
        notes: (string-utf8 512)
    }
)

(define-map shipping-milestones
    { harvest-id: uint, milestone-id: uint }
    {
        location: (string-utf8 256),
        timestamp: uint,
        recorded-by: principal,
        temperature: (optional int),
        humidity: (optional uint),
        notes: (string-utf8 512),
        milestone-type: (string-ascii 64)
    }
)

(define-map harvest-cert-count
    { harvest-id: uint }
    { count: uint }
)

(define-map harvest-milestone-count
    { harvest-id: uint }
    { count: uint }
)

(define-map farmer-harvests
    { farmer: principal, index: uint }
    { harvest-id: uint }
)

(define-map farmer-harvest-count
    { farmer: principal }
    { count: uint }
)

(define-map authorized-certifiers
    { certifier: principal }
    { authorized: bool, authorized-at: uint }
)

;; Private Functions
(define-private (increment-harvest-nonce)
    (let ((current-nonce (var-get harvest-nonce)))
        (var-set harvest-nonce (+ current-nonce u1))
        current-nonce
    )
)

(define-private (increment-milestone-nonce)
    (let ((current-nonce (var-get milestone-nonce)))
        (var-set milestone-nonce (+ current-nonce u1))
        current-nonce
    )
)

(define-private (add-farmer-harvest (farmer principal) (harvest-id uint))
    (let (
        (current-count (default-to u0 (get count (map-get? farmer-harvest-count { farmer: farmer }))))
    )
        (map-set farmer-harvests { farmer: farmer, index: current-count } { harvest-id: harvest-id })
        (map-set farmer-harvest-count { farmer: farmer } { count: (+ current-count u1) })
        true
    )
)

(define-private (is-certifier-authorized (certifier principal))
    (default-to false (get authorized (map-get? authorized-certifiers { certifier: certifier })))
)

;; Public Functions

;; Register a new harvest
(define-public (register-harvest
    (product-name (string-utf8 128))
    (quantity uint)
    (unit (string-ascii 32))
    (quality-grade uint)
    (harvest-date uint)
    (destination (string-utf8 256))
    (buyer (optional principal))
)
    (let (
        (harvest-id (increment-harvest-nonce))
        (farmer tx-sender)
    )
        (asserts! (> quantity u0) err-invalid-quantity)
        (asserts! 
            (or 
                (is-eq quality-grade grade-premium)
                (is-eq quality-grade grade-standard)
                (is-eq quality-grade grade-basic)
            )
            err-invalid-data
        )
        
        (map-set harvests
            { harvest-id: harvest-id }
            {
                farmer: farmer,
                product-name: product-name,
                quantity: quantity,
                unit: unit,
                quality-grade: quality-grade,
                harvest-date: harvest-date,
                registered-at: stacks-block-height,
                status: harvest-registered,
                destination: destination,
                buyer: buyer
            }
        )
        
        (map-set harvest-cert-count { harvest-id: harvest-id } { count: u0 })
        (map-set harvest-milestone-count { harvest-id: harvest-id } { count: u0 })
        (add-farmer-harvest farmer harvest-id)
        
        (ok harvest-id)
    )
)

;; Add quality certification to a harvest
(define-public (add-quality-certification
    (harvest-id uint)
    (cert-type (string-ascii 64))
    (cert-number (string-ascii 128))
    (issued-date uint)
    (expiry-date uint)
    (notes (string-utf8 512))
)
    (let (
        (harvest (unwrap! (map-get? harvests { harvest-id: harvest-id }) err-not-found))
        (certifier tx-sender)
        (cert-count (default-to u0 (get count (map-get? harvest-cert-count { harvest-id: harvest-id }))))
    )
        (asserts! (is-certifier-authorized certifier) err-unauthorized)
        (asserts! (< issued-date expiry-date) err-invalid-data)
        
        (map-set quality-certifications
            { harvest-id: harvest-id, cert-index: cert-count }
            {
                certifier: certifier,
                cert-type: cert-type,
                cert-number: cert-number,
                issued-date: issued-date,
                expiry-date: expiry-date,
                verified: true,
                notes: notes
            }
        )
        
        (map-set harvest-cert-count { harvest-id: harvest-id } { count: (+ cert-count u1) })
        
        (if (is-eq (get status harvest) harvest-registered)
            (map-set harvests
                { harvest-id: harvest-id }
                (merge harvest { status: harvest-certified })
            )
            true
        )
        
        (ok cert-count)
    )
)

;; Update shipping milestone
(define-public (update-shipping-milestone
    (harvest-id uint)
    (location (string-utf8 256))
    (temperature (optional int))
    (humidity (optional uint))
    (notes (string-utf8 512))
    (milestone-type (string-ascii 64))
)
    (let (
        (harvest (unwrap! (map-get? harvests { harvest-id: harvest-id }) err-not-found))
        (milestone-count (default-to u0 (get count (map-get? harvest-milestone-count { harvest-id: harvest-id }))))
        (milestone-id (increment-milestone-nonce))
    )
        (map-set shipping-milestones
            { harvest-id: harvest-id, milestone-id: milestone-id }
            {
                location: location,
                timestamp: stacks-block-height,
                recorded-by: tx-sender,
                temperature: temperature,
                humidity: humidity,
                notes: notes,
                milestone-type: milestone-type
            }
        )
        
        (map-set harvest-milestone-count { harvest-id: harvest-id } { count: (+ milestone-count u1) })
        
        (if (is-eq (get status harvest) harvest-certified)
            (map-set harvests
                { harvest-id: harvest-id }
                (merge harvest { status: harvest-in-transit })
            )
            true
        )
        
        (ok milestone-id)
    )
)

;; Mark harvest as delivered
(define-public (mark-delivered (harvest-id uint))
    (let (
        (harvest (unwrap! (map-get? harvests { harvest-id: harvest-id }) err-not-found))
        (buyer (get buyer harvest))
        (farmer (get farmer harvest))
        (caller tx-sender)
    )
        (asserts! 
            (or
                (is-eq caller farmer)
                (is-eq (some caller) buyer)
            )
            err-unauthorized
        )
        (asserts! (is-eq (get status harvest) harvest-in-transit) err-invalid-status)
        
        (map-set harvests
            { harvest-id: harvest-id }
            (merge harvest { status: harvest-delivered })
        )
        
        (ok true)
    )
)

;; Verify delivery and quality
(define-public (verify-delivery (harvest-id uint))
    (let (
        (harvest (unwrap! (map-get? harvests { harvest-id: harvest-id }) err-not-found))
        (buyer (get buyer harvest))
        (caller tx-sender)
    )
        (asserts! (is-eq (some caller) buyer) err-unauthorized)
        (asserts! (is-eq (get status harvest) harvest-delivered) err-invalid-status)
        
        (map-set harvests
            { harvest-id: harvest-id }
            (merge harvest { status: harvest-verified })
        )
        
        (ok true)
    )
)

;; Authorize a certifier (only contract owner)
(define-public (authorize-certifier (certifier principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set authorized-certifiers
            { certifier: certifier }
            { authorized: true, authorized-at: stacks-block-height }
        )
        
        (ok true)
    )
)

;; Revoke certifier authorization (only contract owner)
(define-public (revoke-certifier (certifier principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set authorized-certifiers
            { certifier: certifier }
            { authorized: false, authorized-at: stacks-block-height }
        )
        
        (ok true)
    )
)

;; Update harvest buyer
(define-public (update-harvest-buyer (harvest-id uint) (new-buyer principal))
    (let (
        (harvest (unwrap! (map-get? harvests { harvest-id: harvest-id }) err-not-found))
        (farmer (get farmer harvest))
    )
        (asserts! (is-eq tx-sender farmer) err-unauthorized)
        
        (map-set harvests
            { harvest-id: harvest-id }
            (merge harvest { buyer: (some new-buyer) })
        )
        
        (ok true)
    )
)

;; Read-only Functions

(define-read-only (get-harvest-details (harvest-id uint))
    (ok (map-get? harvests { harvest-id: harvest-id }))
)

(define-read-only (get-certification-details (harvest-id uint) (cert-index uint))
    (ok (map-get? quality-certifications { harvest-id: harvest-id, cert-index: cert-index }))
)

(define-read-only (get-milestone-details (harvest-id uint) (milestone-id uint))
    (ok (map-get? shipping-milestones { harvest-id: harvest-id, milestone-id: milestone-id }))
)

(define-read-only (get-harvest-cert-count (harvest-id uint))
    (ok (default-to u0 (get count (map-get? harvest-cert-count { harvest-id: harvest-id }))))
)

(define-read-only (get-harvest-milestone-count (harvest-id uint))
    (ok (default-to u0 (get count (map-get? harvest-milestone-count { harvest-id: harvest-id }))))
)

(define-read-only (get-farmer-harvest-count (farmer principal))
    (ok (default-to u0 (get count (map-get? farmer-harvest-count { farmer: farmer }))))
)

(define-read-only (get-harvest-status (harvest-id uint))
    (ok (get status (unwrap! (map-get? harvests { harvest-id: harvest-id }) err-not-found)))
)

(define-read-only (is-certifier (certifier principal))
    (ok (is-certifier-authorized certifier))
)

(define-read-only (get-current-harvest-nonce)
    (ok (var-get harvest-nonce))
)

(define-read-only (get-current-milestone-nonce)
    (ok (var-get milestone-nonce))
)

