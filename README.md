# Fair Trade Farmer Payments

A blockchain-based payment system ensuring fair compensation for small-scale farmers through transparent supply chain tracking and secure escrow services.

## Overview

Fair Trade Farmer Payments is a decentralized platform built on the Stacks blockchain using Clarity smart contracts. The system provides direct payment mechanisms to farmers while guaranteeing transparency and fairness throughout the agricultural supply chain.

## Problem Statement

Small-scale farmers often face challenges in receiving fair compensation for their products due to:
- Lack of transparency in supply chains
- Delayed or unfair payment terms
- No guarantee of payment upon delivery
- Difficulty in proving quality standards and delivery milestones

## Solution

This platform provides two core smart contracts that work together to ensure fair trade practices:

### 1. Harvest Escrow Contract
Locks buyer payments in a secure escrow until delivery and quality standards are met. This ensures farmers receive guaranteed payment upon successful delivery while protecting buyers from non-delivery or quality issues.

**Key Features:**
- Secure fund locking mechanism
- Automated release based on quality verification
- Dispute resolution capabilities
- Multi-party transaction support

### 2. Supply Chain Verifier Contract
Confirms and tracks critical supply chain data including harvest quantities, quality certifications, and shipping milestones from farm to buyer.

**Key Features:**
- Immutable record keeping
- Quality certification tracking
- Milestone-based verification
- End-to-end transparency from farm to buyer

## Benefits

**For Farmers:**
- Guaranteed payment upon delivery
- Fair price mechanisms
- Reduced payment delays
- Increased trust with buyers

**For Buyers:**
- Quality assurance
- Transparent supply chain
- Reduced fraud risk
- Verified delivery tracking

**For the Supply Chain:**
- Complete transparency
- Reduced intermediaries
- Lower transaction costs
- Improved efficiency

## Technical Architecture

Built on the Stacks blockchain, leveraging:
- **Clarity smart contracts** for secure, decidable transactions
- **Immutable ledger** for transparent record keeping
- **Decentralized execution** for trustless operations
- **Bitcoin settlement** for maximum security

## Contract Structure

```
Fair-Trade-Farmer-Payments/
├── contracts/
│   ├── harvest-escrow.clar
│   └── supply-chain-verifier.clar
├── tests/
├── settings/
└── Clarinet.toml
```

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js (v14 or higher)
- Git

### Installation

```bash
# Clone the repository
git clone https://github.com/marrymichael0963-alt/Fair-Trade-Farmer-Payments.git

# Navigate to project directory
cd Fair-Trade-Farmer-Payments

# Install dependencies
npm install

# Check contracts
clarinet check
```

### Running Tests

```bash
clarinet test
```

### Development

```bash
# Create a new contract
clarinet contract new <contract-name>

# Check syntax
clarinet check

# Run in console
clarinet console
```

## Smart Contract Functions

### Harvest Escrow
- `create-escrow`: Initialize a new escrow agreement
- `deposit-funds`: Lock buyer payment in escrow
- `release-payment`: Release funds to farmer upon verification
- `cancel-escrow`: Cancel and refund if conditions not met
- `get-escrow-details`: Query escrow information

### Supply Chain Verifier
- `register-harvest`: Record new harvest details
- `add-quality-cert`: Attach quality certification
- `update-shipping`: Track shipping milestones
- `verify-delivery`: Confirm final delivery
- `get-harvest-status`: Query current harvest status

## Use Cases

1. **Direct Farm-to-Restaurant**: Restaurants can purchase directly from farmers with guaranteed quality and delivery
2. **Cooperative Farming**: Groups of farmers can collectively manage larger orders
3. **Fair Trade Certification**: Automatic verification and tracking of fair trade compliance
4. **Export Operations**: International buyers can ensure quality standards before payment release

## Roadmap

- [x] Core escrow functionality
- [x] Supply chain verification
- [ ] Integration with IoT sensors for automated quality checks
- [ ] Mobile application for farmers
- [ ] Multi-currency support
- [ ] Insurance integration

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## License

MIT License

## Contact

For questions or support, please open an issue in the GitHub repository.

## Acknowledgments

Built with Clarinet and the Stacks blockchain ecosystem to promote fair trade practices and support small-scale farmers worldwide.
