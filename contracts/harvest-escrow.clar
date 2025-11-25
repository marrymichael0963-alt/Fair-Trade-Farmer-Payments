;; harvest-escrow.clar
;; Locks buyer payments and releases funds when delivery and quality standards are met

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-invalid-amount (err u106))
(define-constant err-invalid-participants (err u107))

;; Escrow status constants
(define-constant status-created u1)
(define-constant status-funded u2)
(define-constant status-in-delivery u3)
(define-constant status-completed u4)
(define-constant status-cancelled u5)
(define-constant status-disputed u6)

;; Data Variables
(define-data-var escrow-nonce uint u0)

;; Data Maps
(define-map escrows
    { escrow-id: uint }
    {
        farmer: principal,
        buyer: principal,
        verifier: (optional principal),
        amount: uint,
        status: uint,
        created-at: uint,
        funded-at: (optional uint),
        completed-at: (optional uint),
        harvest-id: (string-ascii 64),
        description: (string-utf8 256)
    }
)

(define-map escrow-disputes
    { escrow-id: uint }
    {
        raised-by: principal,
        reason: (string-utf8 512),
        raised-at: uint,
        resolved: bool
    }
)

(define-map farmer-escrows
    { farmer: principal, index: uint }
    { escrow-id: uint }
)

(define-map buyer-escrows
    { buyer: principal, index: uint }
    { escrow-id: uint }
)

(define-map farmer-escrow-count
    { farmer: principal }
    { count: uint }
)

(define-map buyer-escrow-count
    { buyer: principal }
    { count: uint }
)

;; Private Functions
(define-private (increment-nonce)
    (let ((current-nonce (var-get escrow-nonce)))
        (var-set escrow-nonce (+ current-nonce u1))
        current-nonce
    )
)

(define-private (add-farmer-escrow (farmer principal) (escrow-id uint))
    (let (
        (current-count (default-to u0 (get count (map-get? farmer-escrow-count { farmer: farmer }))))
    )
        (map-set farmer-escrows { farmer: farmer, index: current-count } { escrow-id: escrow-id })
        (map-set farmer-escrow-count { farmer: farmer } { count: (+ current-count u1) })
        true
    )
)

(define-private (add-buyer-escrow (buyer principal) (escrow-id uint))
    (let (
        (current-count (default-to u0 (get count (map-get? buyer-escrow-count { buyer: buyer }))))
    )
        (map-set buyer-escrows { buyer: buyer, index: current-count } { escrow-id: escrow-id })
        (map-set buyer-escrow-count { buyer: buyer } { count: (+ current-count u1) })
        true
    )
)

;; Public Functions

;; Create a new escrow agreement
(define-public (create-escrow 
    (farmer principal)
    (amount uint)
    (harvest-id (string-ascii 64))
    (description (string-utf8 256))
    (verifier (optional principal))
)
    (let (
        (escrow-id (increment-nonce))
        (buyer tx-sender)
    )
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (not (is-eq farmer buyer)) err-invalid-participants)
        
        (map-set escrows
            { escrow-id: escrow-id }
            {
                farmer: farmer,
                buyer: buyer,
                verifier: verifier,
                amount: amount,
                status: status-created,
                created-at: stacks-block-height,
                funded-at: none,
                completed-at: none,
                harvest-id: harvest-id,
                description: description
            }
        )
        
        (add-farmer-escrow farmer escrow-id)
        (add-buyer-escrow buyer escrow-id)
        
        (ok escrow-id)
    )
)

;; Deposit funds into escrow
(define-public (deposit-funds (escrow-id uint))
    (let (
        (escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) err-not-found))
        (buyer (get buyer escrow))
        (amount (get amount escrow))
    )
        (asserts! (is-eq tx-sender buyer) err-unauthorized)
        (asserts! (is-eq (get status escrow) status-created) err-invalid-status)
        
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow {
                status: status-funded,
                funded-at: (some stacks-block-height)
            })
        )
        
        (ok true)
    )
)

;; Update escrow status to in-delivery
(define-public (mark-in-delivery (escrow-id uint))
    (let (
        (escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) err-not-found))
        (farmer (get farmer escrow))
    )
        (asserts! (is-eq tx-sender farmer) err-unauthorized)
        (asserts! (is-eq (get status escrow) status-funded) err-invalid-status)
        
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow { status: status-in-delivery })
        )
        
        (ok true)
    )
)

;; Release payment to farmer upon successful delivery
(define-public (release-payment (escrow-id uint))
    (let (
        (escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) err-not-found))
        (buyer (get buyer escrow))
        (verifier (get verifier escrow))
        (farmer (get farmer escrow))
        (amount (get amount escrow))
        (caller tx-sender)
    )
        (asserts! 
            (or 
                (is-eq caller buyer)
                (is-eq (some caller) verifier)
            )
            err-unauthorized
        )
        (asserts! (is-eq (get status escrow) status-in-delivery) err-invalid-status)
        
        (try! (as-contract (stx-transfer? amount tx-sender farmer)))
        
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow {
                status: status-completed,
                completed-at: (some stacks-block-height)
            })
        )
        
        (ok true)
    )
)

;; Cancel escrow and refund buyer (only if not yet funded or by mutual agreement)
(define-public (cancel-escrow (escrow-id uint))
    (let (
        (escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) err-not-found))
        (buyer (get buyer escrow))
        (farmer (get farmer escrow))
        (amount (get amount escrow))
        (escrow-status (get status escrow))
        (caller tx-sender)
    )
        (asserts! 
            (or 
                (is-eq caller buyer)
                (is-eq caller farmer)
            )
            err-unauthorized
        )
        
        (if (is-eq escrow-status status-funded)
            (begin
                (try! (as-contract (stx-transfer? amount tx-sender buyer)))
                (map-set escrows
                    { escrow-id: escrow-id }
                    (merge escrow { status: status-cancelled })
                )
                (ok true)
            )
            (if (is-eq escrow-status status-created)
                (begin
                    (map-set escrows
                        { escrow-id: escrow-id }
                        (merge escrow { status: status-cancelled })
                    )
                    (ok true)
                )
                err-invalid-status
            )
        )
    )
)

;; Raise a dispute
(define-public (raise-dispute (escrow-id uint) (reason (string-utf8 512)))
    (let (
        (escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) err-not-found))
        (buyer (get buyer escrow))
        (farmer (get farmer escrow))
        (caller tx-sender)
    )
        (asserts! 
            (or 
                (is-eq caller buyer)
                (is-eq caller farmer)
            )
            err-unauthorized
        )
        (asserts! 
            (or
                (is-eq (get status escrow) status-funded)
                (is-eq (get status escrow) status-in-delivery)
            )
            err-invalid-status
        )
        
        (map-set escrow-disputes
            { escrow-id: escrow-id }
            {
                raised-by: caller,
                reason: reason,
                raised-at: stacks-block-height,
                resolved: false
            }
        )
        
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow { status: status-disputed })
        )
        
        (ok true)
    )
)

;; Read-only Functions

(define-read-only (get-escrow-details (escrow-id uint))
    (ok (map-get? escrows { escrow-id: escrow-id }))
)

(define-read-only (get-dispute-details (escrow-id uint))
    (ok (map-get? escrow-disputes { escrow-id: escrow-id }))
)

(define-read-only (get-farmer-escrow-count (farmer principal))
    (ok (default-to u0 (get count (map-get? farmer-escrow-count { farmer: farmer }))))
)

(define-read-only (get-buyer-escrow-count (buyer principal))
    (ok (default-to u0 (get count (map-get? buyer-escrow-count { buyer: buyer }))))
)

(define-read-only (get-escrow-status (escrow-id uint))
    (ok (get status (unwrap! (map-get? escrows { escrow-id: escrow-id }) err-not-found)))
)

(define-read-only (get-current-nonce)
    (ok (var-get escrow-nonce))
)

