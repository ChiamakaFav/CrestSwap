# CrestSwap

A decentralized exchange protocol built on the Stacks blockchain, secured by Bitcoin finality. CrestSwap implements a constant-product automated market maker (AMM) for trustless token swaps.

## Overview

CrestSwap enables users to:
- Launch exchange channels for any token pair
- Provide liquidity and earn trading fees
- Execute token swaps with slippage protection
- Unstake and claim proportional channel shares

## Features

### Exchange Channels
- **Permissionless Creation**: Anyone can launch a new channel for any token pair
- **Constant Product Formula**: Uses the x*y=k pricing model for predictable swap rates
- **0.3% Trading Fee**: Accrues to liquidity providers

### Liquidity Management
- **Stake Channel**: Supply token pairs to earn CREST tokens
- **Unstake Channel**: Burn CREST tokens to withdraw proportional assets
- **Slippage Protection**: Minimum output parameters prevent unfavorable trades

### Swap Functions
- **Bidirectional Swaps**: Trade gem-a for gem-b or vice versa
- **Simulate System**: Simulate swap outputs before execution
- **MEV Protection**: Slippage limits guard against front-running

## Architecture

### State Variables
- `channel-count`: Tracks total number of channels created

### Data Maps
- `crest-channels`: Stores channel metadata and token flows
- `crest-balances`: Tracks CREST token balances per staker
- `channel-map`: Maps token pairs to channel IDs

### Key Functions

#### Read-Only
- `get-channel`: Retrieve channel data by ID
- `get-crest-balance`: Check CREST token balance for a staker
- `find-channel`: Look up channel ID by token pair
- `calc-output`: Calculate swap output with fees applied
- `simulate-swap`: Simulate swap result before execution

#### Public
- `launch-channel`: Initialise a new exchange channel with seed amounts
- `stake-channel`: Deposit assets and mint CREST tokens
- `unstake-channel`: Burn CREST tokens and withdraw assets
- `swap-gem-a-for-b`: Execute gem-a to gem-b swap
- `swap-gem-b-for-a`: Execute gem-b to gem-a swap

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u300 | err-unauthorized | Caller lacks required permissions |
| u301 | err-paused | Contract operations are paused |
| u302 | err-insufficient-liquidity | Channel lacks sufficient flow |
| u303 | err-invalid-value | Invalid calculation result |
| u304 | err-slippage-exceeded | Output below minimum threshold |
| u305 | err-zero-amount | Zero amount provided |
| u306 | err-channel-exists | Channel already exists for token pair |
| u307 | err-channel-not-found | Channel does not exist |
| u308 | err-insufficient-balance | Insufficient CREST token balance |

## Usage Examples

### Launching a Channel
```clarity
(contract-call? .crestswap launch-channel
  'SP2..gem-a
  'SP2..gem-b
  u1000000
  u1000000)
```

### Staking a Channel
```clarity
(contract-call? .crestswap stake-channel
  u0        ;; channel-id
  u500000   ;; amount-a
  u500000   ;; amount-b
  u1000)    ;; min-crest
```

### Swapping Tokens
```clarity
(contract-call? .crestswap swap-gem-a-for-b
  u0        ;; channel-id
  u10000    ;; amount-in
  u9500)    ;; min-out
```

### Unstaking a Channel
```clarity
(contract-call? .crestswap unstake-channel
  u0       ;; channel-id
  u5000    ;; crest-burned
  u4900    ;; min-a
  u4900)   ;; min-b
```

## Security Considerations

- Always use minimum output parameters to guard against slippage
- Verify channel data before executing large trades
- Large swaps may experience significant price impact
- Liquidity providers may be exposed to impermanent loss

## Technical Specifications

- **Language**: Clarity
- **Blockchain**: Stacks
- **Security**: Bitcoin-anchored
- **Fee**: 0.3% per swap to liquidity providers
- **Pricing Model**: Constant product (x*y=k)
- **LP Token**: CREST

## Development

### Prerequisites
- Clarinet CLI
- Stacks wallet
- Node.js (for testing)

### Testing
```bash
clarinet test
```

### Deployment
```bash
clarinet deploy
```