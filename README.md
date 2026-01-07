A decentralized inheritance management system built on the Stacks blockchain using Clarity smart contracts. This project enables individuals to securely lock digital assets and configure automatic distribution to designated beneficiaries upon verification of specific conditions.

## Overview

The Inheritance Vault smart contract provides a trustless solution for managing digital asset inheritance. Asset owners can create vaults, deposit STX tokens, designate beneficiaries, and establish verification mechanisms that trigger automatic asset distribution when conditions are met.

## Core Features

### Vault Management
- Create individual inheritance vaults with customizable parameters
- Lock STX tokens securely within the contract
- Set expiration timestamps for vault activation
- Manage multiple beneficiaries per vault
- Cancel vaults and withdraw assets before expiration

### Beneficiary System
- Assign primary and backup beneficiaries
- Configure individual allocation percentages
- Verify beneficiary identity through cryptographic proofs
- Track beneficiary claim status
- Support for multiple beneficiaries per vault

### Verification & Claims
- Time-based verification (expiration date must pass)
- Owner inactivity detection
- Cryptographic proof submission for beneficiary verification
- Automated asset distribution upon successful verification
- Partial claims support for multiple beneficiaries

### Security Features
- Owner-only vault management
- Proof-based beneficiary authentication
- Emergency withdrawal capabilities
- Vault locking mechanisms
- Anti-fraud verification requirements

## Technical Architecture

The contract uses Clarity's native data structures including maps for vault storage, beneficiary tracking, and claim history. All monetary values are handled in micro-STX (uSTX) for precision.

### Data Structures

**Vaults**: Store owner information, total balance, expiration timestamp, verification proof hash, claim status, and lock state.

**Beneficiaries**: Map beneficiary principals to their allocated percentages and verification status.

**Claims**: Track all distribution events with timestamps and amounts.

## Usage Workflow

1. **Vault Creation**: Owner creates a vault with expiration date and initial deposit
2. **Add Beneficiaries**: Owner adds one or more beneficiaries with allocation percentages
3. **Set Verification**: Owner establishes proof hash for beneficiary verification
4. **Wait Period**: Vault remains locked until expiration date passes
5. **Beneficiary Verification**: Beneficiaries submit verification proofs
6. **Asset Distribution**: Verified beneficiaries claim their allocated portions
7. **Completion**: Vault marks as claimed after all distributions

## Security Considerations

- Verification proofs should be securely communicated to beneficiaries through off-chain channels
- Expiration dates should account for reasonable verification timeframes
- Owners should maintain backup proof documentation
- Beneficiary percentages must total 100% for complete distribution

## Smart Contract Functions

The contract exposes public functions for vault lifecycle management, beneficiary administration, verification proof handling, and asset claiming. Read-only functions provide vault status, beneficiary information, and claim history queries.

## Development

Built using Clarinet CLI for Stacks blockchain development. The project follows standard Clarity best practices with comprehensive error handling and validation.

## License

MIT License - Open source inheritance management for the blockchain era.
