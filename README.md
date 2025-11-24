# BuildMilestone

A robust escrow system for construction projects built on the Stacks blockchain, utilizing multi-signature verification to release tokenized funds upon milestone completion.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage](#usage)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Considerations](#security-considerations)
- [Error Codes](#error-codes)
- [License](#license)

## Overview

BuildMilestone is a Clarity smart contract designed to facilitate secure and transparent payment management for construction projects. The contract acts as an escrow system where clients can deposit STX tokens that are released to contractors only after designated verifiers confirm milestone completion. This multi-signature approach ensures accountability and reduces disputes in construction project payments.

## Features

- **Escrow Management**: Secure holding of STX tokens until milestone completion
- **Multi-Signature Verification**: Configurable threshold-based approval system requiring multiple verifiers
- **Milestone Tracking**: Complete lifecycle management from creation through payment
- **Role-Based Access Control**: Distinct permissions for clients, contractors, and verifiers
- **Project Lifecycle Management**: Support for active, completed, and cancelled project states
- **Transparent Fund Tracking**: Real-time visibility into escrowed and released amounts
- **Deadline Support**: Optional deadline setting for milestones
- **Refund Capability**: Automatic refund of remaining escrow upon project cancellation

## Technical Specifications

| Property | Value |
|----------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Token | STX (native) |

### Data Structures

**Project States:**
- `STATUS-ACTIVE (u1)`: Project is ongoing
- `STATUS-COMPLETED (u2)`: All milestones completed
- `STATUS-CANCELLED (u3)`: Project cancelled, funds refunded

**Milestone States:**
- `MILESTONE-PENDING (u1)`: Created but not started
- `MILESTONE-IN-PROGRESS (u2)`: Contractor working on it
- `MILESTONE-SUBMITTED (u3)`: Submitted for verification
- `MILESTONE-APPROVED (u4)`: Verified, ready for payment
- `MILESTONE-PAID (u5)`: Payment released

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) (optional, for deployment)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-username/BuildMilestone.git
cd BuildMilestone
```

2. Navigate to the contract directory:
```bash
cd BuildMilestone_contract
```

3. Install dependencies and check contract:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

## Usage

### Workflow Overview

1. **Client creates a project** specifying the contractor and verification threshold
2. **Client adds verifiers** (trusted third parties, inspectors, or oracles)
3. **Client adds milestones** with descriptions, amounts, and deadlines
4. **Client funds the escrow** with STX tokens
5. **Contractor starts and submits milestones** as work is completed
6. **Verifiers verify milestones** - when threshold is met, milestone is approved
7. **Client releases funds** for approved milestones
8. **Client completes or cancels project** when finished

### Example Usage

#### Creating a Project

```clarity
;; Create a new project with 2-of-3 multi-sig verification
(contract-call? .BuildMilestone create-project
    'SP2CONTRACTOR123... ;; contractor address
    u1000000            ;; total budget: 1 STX = 1,000,000 microSTX
    u2                  ;; verification threshold: 2 verifiers required
)
```

#### Adding Verifiers

```clarity
;; Add trusted verifiers to the project
(contract-call? .BuildMilestone add-verifier u1 'SP2VERIFIER1...)
(contract-call? .BuildMilestone add-verifier u1 'SP2VERIFIER2...)
(contract-call? .BuildMilestone add-verifier u1 'SP2VERIFIER3...)
```

#### Adding a Milestone

```clarity
;; Add a milestone for foundation work
(contract-call? .BuildMilestone add-milestone
    u1                              ;; project ID
    "Foundation and groundwork"     ;; description
    u300000                         ;; amount: 0.3 STX
    u1000                           ;; deadline: block height
)
```

#### Funding the Escrow

```clarity
;; Fund the project escrow
(contract-call? .BuildMilestone fund-escrow u1 u1000000)
```

#### Contractor Workflow

```clarity
;; Start working on milestone
(contract-call? .BuildMilestone start-milestone u1 u1)

;; Submit milestone for verification
(contract-call? .BuildMilestone submit-milestone u1 u1)
```

#### Verifier Approval

```clarity
;; Verifier approves the milestone
(contract-call? .BuildMilestone verify-milestone u1 u1)
```

#### Releasing Funds

```clarity
;; Client releases funds after approval
(contract-call? .BuildMilestone release-milestone-funds u1 u1)
```

## Contract Functions

### Public Functions

#### Project Management

| Function | Parameters | Description | Access |
|----------|------------|-------------|--------|
| `create-project` | `contractor: principal`, `total-budget: uint`, `verification-threshold: uint` | Creates a new construction project | Anyone |
| `fund-escrow` | `project-id: uint`, `amount: uint` | Deposits STX into project escrow | Client |
| `complete-project` | `project-id: uint` | Marks project as completed | Client |
| `cancel-project` | `project-id: uint` | Cancels project and refunds escrow | Client |

#### Verifier Management

| Function | Parameters | Description | Access |
|----------|------------|-------------|--------|
| `add-verifier` | `project-id: uint`, `verifier: principal` | Adds a verifier to the project | Client |
| `remove-verifier` | `project-id: uint`, `verifier: principal` | Removes a verifier from the project | Client |

#### Milestone Management

| Function | Parameters | Description | Access |
|----------|------------|-------------|--------|
| `add-milestone` | `project-id: uint`, `description: string-ascii`, `amount: uint`, `deadline: uint` | Adds a new milestone | Client |
| `start-milestone` | `project-id: uint`, `milestone-id: uint` | Marks milestone as in-progress | Contractor |
| `submit-milestone` | `project-id: uint`, `milestone-id: uint` | Submits milestone for verification | Contractor |
| `verify-milestone` | `project-id: uint`, `milestone-id: uint` | Verifies a submitted milestone | Verifier |
| `release-milestone-funds` | `project-id: uint`, `milestone-id: uint` | Releases payment for approved milestone | Client |

### Read-Only Functions

| Function | Parameters | Returns | Description |
|----------|------------|---------|-------------|
| `get-project` | `project-id: uint` | `optional project` | Returns project details |
| `get-milestone` | `project-id: uint`, `milestone-id: uint` | `optional milestone` | Returns milestone details |
| `is-verifier` | `project-id: uint`, `verifier: principal` | `bool` | Checks if address is active verifier |
| `get-verification` | `project-id: uint`, `milestone-id: uint`, `verifier: principal` | `optional verification` | Returns verification record |
| `get-verifier-count` | `project-id: uint` | `{count: uint}` | Returns number of project verifiers |
| `get-project-nonce` | None | `uint` | Returns current project ID counter |
| `is-milestone-fully-verified` | `project-id: uint`, `milestone-id: uint` | `bool` | Checks if verification threshold is met |
| `get-escrow-balance` | `project-id: uint` | `response uint` | Returns current escrow balance |

## Deployment Guide

### Testnet Deployment

1. Configure your Clarinet.toml with testnet settings

2. Generate a deployment plan:
```bash
clarinet deployment generate --testnet
```

3. Deploy the contract:
```bash
clarinet deployment apply --testnet
```

### Mainnet Deployment

1. Ensure thorough testing on testnet

2. Generate mainnet deployment plan:
```bash
clarinet deployment generate --mainnet
```

3. Review the deployment costs and settings

4. Deploy to mainnet:
```bash
clarinet deployment apply --mainnet
```

### Using Stacks CLI

```bash
stx deploy_contract BuildMilestone.clar BuildMilestone \
    --testnet \
    --privateKey <your-private-key>
```

## Security Considerations

### Access Control

- **Client-only operations**: Project creation, funding, adding verifiers, adding milestones, releasing funds, project completion/cancellation
- **Contractor-only operations**: Starting and submitting milestones
- **Verifier-only operations**: Verifying milestones

### Built-in Protections

1. **Double-verification prevention**: Verifiers cannot verify the same milestone twice
2. **Status validation**: Functions check for valid state transitions
3. **Balance checks**: Fund releases verify sufficient escrow balance
4. **Threshold validation**: Requires at least one verifier (threshold > 0)

### Recommendations

1. **Choose verifiers carefully**: Select trusted, independent third parties
2. **Set appropriate thresholds**: Balance security with practicality (e.g., 2-of-3)
3. **Fund incrementally**: Consider funding in stages rather than full budget upfront
4. **Monitor milestone deadlines**: Deadlines are stored but not enforced by the contract
5. **Audit before mainnet**: Have the contract audited before deploying with real funds
6. **Test thoroughly**: Use testnet extensively before mainnet deployment

### Known Limitations

- Milestone descriptions are limited to 256 ASCII characters
- Deadlines are informational only (no automatic expiration)
- No dispute resolution mechanism built-in
- Verifiers cannot be replaced once they've verified a milestone

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `ERR-NOT-AUTHORIZED` | Caller lacks permission for this action |
| u101 | `ERR-PROJECT-NOT-FOUND` | Project ID does not exist |
| u102 | `ERR-MILESTONE-NOT-FOUND` | Milestone ID does not exist |
| u103 | `ERR-INVALID-STATUS` | Invalid state transition attempted |
| u104 | `ERR-INSUFFICIENT-FUNDS` | Not enough funds in escrow |
| u105 | `ERR-ALREADY-VERIFIED` | Verifier already verified this milestone |
| u106 | `ERR-NOT-VERIFIER` | Caller is not a project verifier |
| u107 | `ERR-MILESTONE-NOT-COMPLETE` | Milestone not approved for payment |
| u108 | `ERR-INVALID-AMOUNT` | Amount must be greater than zero |
| u109 | `ERR-TRANSFER-FAILED` | STX transfer failed |
| u110 | `ERR-PROJECT-EXISTS` | Project already exists |
| u111 | `ERR-INVALID-THRESHOLD` | Threshold must be greater than zero |

## Contributing

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Submit a pull request

## License

This project is open source. Please check the repository for license details.

---

For questions or support, please open an issue in the repository.
