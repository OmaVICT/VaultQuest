# VaultQuest - Incremental Savings Protocol

A Clarity smart contract for the Stacks blockchain that enables systematic wealth building through goal-based savings vaults.

## Overview

VaultQuest provides a structured approach to savings by allowing users to create personal vaults with defined targets, track their progress, and build wealth incrementally over time. The contract encourages disciplined saving habits while maintaining flexibility for users to withdraw funds when needed.

## Features

### Core Functionality

- **Personal Savings Vaults**: Create customized savings vaults with specific target amounts
- **Flexible Deposits**: Make deposits of any amount at your own pace
- **Progress Tracking**: Monitor your progress toward savings goals in real-time
- **Withdrawal System**: Access your funds with a small withdrawal fee (default 1%)
- **Transaction History**: Complete record of all deposits, withdrawals, and bonuses

### Advanced Features

- **Dynamic Target Updates**: Adjust your savings goals as your needs change
- **Vault Status Control**: Pause and resume deposits by toggling vault status
- **Bonus System**: Contract owner can award bonus credits to incentivize saving
- **Comprehensive Statistics**: Track total deposits, withdrawals, and bonus credits
- **Auto-compound Option**: Enable automatic reinvestment of bonuses (configuration only)

## Contract Structure

### Data Maps

1. **savings-vaults**: Stores vault configuration and current state for each holder
2. **holder-statistics**: Tracks cumulative deposit, withdrawal, and bonus data
3. **transaction-history**: Complete ledger of all vault transactions
4. **holder-transaction-count**: Counter for transaction IDs per holder

### Key Functions

#### Public Functions

- `create-vault`: Initialize a new savings vault with custom parameters
- `make-deposit`: Add funds to your vault
- `make-withdrawal`: Withdraw funds (subject to withdrawal fee)
- `update-target`: Modify your savings goal
- `toggle-vault-status`: Activate or pause your vault
- `award-bonus`: (Owner only) Grant bonus credits to vault holders

#### Read-Only Functions

- `get-vault-info`: Retrieve complete vault details
- `get-holder-stats`: View cumulative statistics
- `calculate-vault-progress`: Get progress percentage and remaining amount
- `get-transaction-record`: Look up specific transaction details
- `get-withdrawal-fee`: Check current withdrawal fee rate

## Usage Examples

### Creating a Vault

```clarity
(contract-call? .vaultquest create-vault 
  "Emergency Fund" 
  u1000000000  ;; Target: 1000 STX
  u50000000    ;; Suggested increment: 50 STX
  u1440        ;; Deposit frequency: ~10 days
  true         ;; Auto-compound enabled
)
```

### Making a Deposit

```clarity
(contract-call? .vaultquest make-deposit u100000000) ;; Deposit 100 STX
```

### Checking Progress

```clarity
(contract-call? .vaultquest calculate-vault-progress tx-sender)
;; Returns: { progress-percentage: u5000, remaining-amount: u500000000 }
;; (50% complete, 500 STX remaining)
```

### Making a Withdrawal

```clarity
(contract-call? .vaultquest make-withdrawal u200000000) ;; Withdraw 200 STX
;; Returns net amount after 1% fee: u198000000 (198 STX)
```

## Fee Structure

- **Withdrawal Fee**: 1% (100 basis points) by default
- **Maximum Fee**: Capped at 10% (1000 basis points)
- **Fee Adjustment**: Only contract owner can modify

The withdrawal fee incentivizes long-term saving while still allowing access to funds when needed.

## Security Features

- **Owner-only Functions**: Administrative functions restricted to contract deployer
- **Input Validation**: All parameters validated for safety
- **Balance Checks**: Prevents over-withdrawal
- **Active Status Control**: Users can pause their vaults at any time

## Error Codes

- `u100`: Owner-only function called by non-owner
- `u101`: Vault not found for specified holder
- `u102`: Vault already exists for holder
- `u103`: Insufficient balance for withdrawal
- `u104`: Invalid parameter provided
- `u105`: Vault is currently locked/inactive
- `u106`: Unauthorized action attempted

## Deployment

Deploy using Clarinet or directly on Stacks blockchain:

```bash
clarinet deploy --manifest-path ./Clarinet.toml
```

## Testing

Run the test suite:

```bash
clarinet test
```
