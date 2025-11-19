
A comprehensive Clarity smart contract system for managing health insurance no-claim bonuses and rebate rewards on the Stacks blockchain.

## Overview

RebateX is a decentralized health insurance rebate system that rewards policyholders with no-claim bonuses based on their claim-free periods. The longer a policyholder goes without making claims, the higher their rebate percentage becomes, incentivizing healthy behavior and responsible insurance usage.

## Key Features

### 🏥 Policy Management
- Create and manage health insurance policies
- Set policy duration (1-5 years)
- Track premium amounts and policy status
- Automatic policy expiration handling

### 💰 Tiered Rebate System
- **Tier 1** (1 year no-claim): 5% rebate
- **Tier 2** (2 years no-claim): 10% rebate  
- **Tier 3** (3 years no-claim): 15% rebate
- **Tier 4** (5+ years no-claim): 25% rebate

### 📋 Claims Processing
- Submit insurance claims with descriptions
- Admin approval/rejection workflow
- Automatic no-claim counter reset upon claim submission
- Complete claims history tracking

### 🎁 Rebate Rewards
- Calculate rebates based on premium and no-claim years
- Secure rebate distribution from contract balance
- Complete rebate history and audit trail
- Eligibility verification system

### 🔧 Administrative Functions
- Contract funding for rebate payouts
- Policy renewal capabilities
- System configuration controls

## Smart Contract Architecture

### Data Structures

#### Policies Map
```clarity
{
  holder: principal,
  premium: uint,
  start-block: uint,
  end-block: uint,
  status: string-ascii,
  no-claim-years: uint,
  total-rebate-earned: uint,
  last-claim-block: uint
}
```

#### Claims Map
```clarity
{
  policy-id: uint,
  holder: principal,
  amount: uint,
  claim-block: uint,
  status: string-ascii,
  description: string-ascii
}
```

#### Rebate History Map
```clarity
{
  policy-id: uint,
  holder: principal,
  rebate-amount: uint,
  rebate-block: uint,
  tier: uint,
  years-no-claim: uint
}
```

## Core Functions

### Public Functions

#### `create-policy`
Creates a new insurance policy with specified premium and duration.
- **Parameters**: `premium (uint)`, `duration-blocks (uint)`
- **Returns**: Policy ID
- **Requirements**: Valid premium amount and duration within limits

#### `submit-claim`
Submits a new insurance claim for processing.
- **Parameters**: `policy-id (uint)`, `amount (uint)`, `description (string-ascii)`
- **Returns**: Claim ID
- **Requirements**: Active policy, valid amount, policy holder authorization

#### `process-claim`
Processes pending claims (admin function).
- **Parameters**: `claim-id (uint)`, `approved (bool)`
- **Returns**: Claim status
- **Requirements**: Contract owner authorization

#### `award-rebate`
Calculates and awards no-claim rebate to eligible policyholders.
- **Parameters**: `policy-id (uint)`
- **Returns**: Rebate amount
- **Requirements**: Policy eligibility, sufficient contract balance

#### `renew-policy`
Renews an existing policy with new duration.
- **Parameters**: `policy-id (uint)`, `new-duration-blocks (uint)`
- **Returns**: New end block
- **Requirements**: Policy holder authorization, valid duration

#### `fund-contract`
Funds the contract for rebate payouts (admin function).
- **Returns**: Funded amount
- **Requirements**: Contract owner authorization

### Read-Only Functions

#### `get-policy`
Retrieves policy details by ID.

#### `get-claim` 
Retrieves claim details by ID.

#### `get-rebate-history`
Retrieves rebate transaction details by ID.

#### `calculate-rebate-percentage`
Calculates rebate percentage based on no-claim years.

#### `is-eligible-for-rebate`
Checks if a policy is eligible for rebate award.

#### `get-rebate-rates`
Returns current rebate tier structure.

## Usage Examples

### Creating a Policy
```clarity
;; Create a 2-year policy with 1000 STX premium
(contract-call? .rebate-system create-policy u1000 u105120)
```

### Submitting a Claim
```clarity
;; Submit a claim for policy #1
(contract-call? .rebate-system submit-claim u1 u500 "Medical consultation")
```

### Awarding a Rebate
```clarity
;; Award rebate for policy #1 after no-claim period
(contract-call? .rebate-system award-rebate u1)
```

## Security Features

- **Access Control**: Owner-only administrative functions
- **Input Validation**: Comprehensive parameter checking
- **Balance Verification**: Ensures sufficient funds for rebate payouts
- **Status Validation**: Prevents invalid state transitions
- **Time-based Logic**: Block-height based eligibility calculations

## Error Codes

- `u100`: Unauthorized access
- `u101`: Policy not found
- `u102`: Invalid amount
- `u103`: Insufficient balance
- `u104`: Claim already exists
- `u105`: Invalid period
- `u106`: Rebate not available
- `u107`: Policy expired
- `u108`: Invalid status

## Development Setup

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for testing

### Installation
```bash
git clone <repository-url>
cd RebateX
clarinet check
```

### Testing
```bash
npm install
npm test
```

## Project Structure
```
RebateX/
├── contracts/
│   └── rebate-system.clar
├── tests/
│   └── rebate-system.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── docs/
│   ├── pr-description.md
│   ├── pr-title.txt
│   └── commit-message.txt
├── Clarinet.toml
├── package.json
└── README.md
```

## Configuration

The contract uses configurable parameters:
- Minimum policy duration: ~1 year (52,560 blocks)
- Maximum policy duration: ~5 years (262,800 blocks)
- Rebate calculation can be enabled/disabled

## Deployment

1. Configure network settings in appropriate `.toml` files
2. Deploy using Clarinet:
```bash
clarinet deploy --network testnet
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Run tests: `clarinet check`
5. Submit a pull request

## License

This project is open source and available under the MIT License.

## Support

For questions and support, please open an issue in the repository.