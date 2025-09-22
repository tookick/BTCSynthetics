# BTCSynthetics

BTCSynthetics is a decentralized automated market maker (AMM) that enables trading of synthetic Bitcoin assets on the Stacks blockchain. It provides liquidity pools, yield farming opportunities, and seamless cross-chain functionality for Bitcoin synthetic assets.

## Features

- **Automated Market Maker (AMM)**: Constant product formula (x * y = k) for efficient price discovery
- **Synthetic Bitcoin (sBTC) Trading**: Trade synthetic Bitcoin tokens against STX
- **Liquidity Provision**: Earn fees by providing liquidity to the sBTC/STX pool
- **Pool Token Rewards**: Receive LP tokens representing your share of the pool
- **Low Trading Fees**: 0.30% trading fee for optimal balance between liquidity and cost
- **Slippage Protection**: Built-in slippage controls to protect traders
- **Minimum Liquidity Lock**: Permanent lock of initial liquidity to prevent pool drainage

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Contract Version**: 1.0.0
- **Clarity Version**: 2
- **Epoch**: 2.5

### Key Parameters

- **Trading Fee**: 0.30% (30 basis points)
- **Maximum Slippage**: 5.00% (500 basis points)
- **Minimum Liquidity**: 1000 units (permanently locked)

### Token Types

- **sBTC**: Synthetic Bitcoin fungible token
- **Pool Token**: Liquidity provider token representing pool share
- **STX**: Native Stacks token (trading pair)

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) for contract development and testing
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Git](https://git-scm.com/)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-repo/BTCSynthetics.git
cd BTCSynthetics
```

2. Navigate to the contract directory:
```bash
cd BTCSynthetics_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
npm test
```

5. Start development environment:
```bash
clarinet console
```

## Usage Examples

### Initialize Pool (Contract Owner Only)

```clarity
;; Initialize the pool with 1000 sBTC and 500000 STX
(contract-call? .BTCSynthetics initialize-pool u1000 u500000)
```

### Add Liquidity

```clarity
;; Add 100 sBTC and proportional STX, minimum 50 pool tokens
(contract-call? .BTCSynthetics add-liquidity u100 u50000 u50)
```

### Remove Liquidity

```clarity
;; Remove 25 pool tokens, minimum 20 sBTC and 10000 STX
(contract-call? .BTCSynthetics remove-liquidity u25 u20 u10000)
```

### Swap STX for sBTC

```clarity
;; Swap 10000 STX for minimum 15 sBTC
(contract-call? .BTCSynthetics swap-stx-for-sbtc u10000 u15)
```

### Swap sBTC for STX

```clarity
;; Swap 20 sBTC for minimum 8000 STX
(contract-call? .BTCSynthetics swap-sbtc-for-stx u20 u8000)
```

## Contract Functions Documentation

### Public Functions

#### `initialize-pool`
Initializes the liquidity pool with initial sBTC and STX amounts.
- **Parameters**: `initial-sbtc-amount (uint)`, `initial-stx-amount (uint)`
- **Access**: Contract owner only
- **Returns**: Initial pool token amount

#### `add-liquidity`
Adds liquidity to the pool and mints pool tokens.
- **Parameters**: `sbtc-amount (uint)`, `stx-amount (uint)`, `min-pool-tokens (uint)`
- **Returns**: Tuple with actual amounts added and pool tokens minted

#### `remove-liquidity`
Removes liquidity from the pool and burns pool tokens.
- **Parameters**: `pool-tokens-amount (uint)`, `min-sbtc (uint)`, `min-stx (uint)`
- **Returns**: Tuple with sBTC and STX amounts returned

#### `swap-stx-for-sbtc`
Swaps STX for sBTC using the AMM formula.
- **Parameters**: `stx-amount (uint)`, `min-sbtc-out (uint)`
- **Returns**: Amount of sBTC received

#### `swap-sbtc-for-stx`
Swaps sBTC for STX using the AMM formula.
- **Parameters**: `sbtc-amount (uint)`, `min-stx-out (uint)`
- **Returns**: Amount of STX received

### Read-Only Functions

#### `get-pool-reserves`
Returns current pool reserves and total supply.
- **Returns**: Tuple with sbtc-reserve, stx-reserve, and pool-token-supply

#### `get-price`
Returns current price (STX per sBTC).
- **Returns**: Current exchange rate

#### `get-stx-to-sbtc-price`
Calculates output amount for STX to sBTC swap.
- **Parameters**: `stx-amount (uint)`
- **Returns**: Expected sBTC output

#### `get-sbtc-to-stx-price`
Calculates output amount for sBTC to STX swap.
- **Parameters**: `sbtc-amount (uint)`
- **Returns**: Expected STX output

#### `get-user-liquidity-position`
Returns user's liquidity provider information.
- **Parameters**: `user (principal)`
- **Returns**: User's liquidity position details

#### `get-user-balances`
Returns user's token balances.
- **Parameters**: `user (principal)`
- **Returns**: Tuple with all token balances

#### `is-pool-initialized`
Checks if the pool has been initialized.
- **Returns**: Boolean indicating initialization status

## Deployment Guide

### Local Development

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy and test contract:
```clarity
;; Deploy contract (automatically done in console)
;; Initialize pool
(contract-call? .BTCSynthetics initialize-pool u1000000 u500000000)
```

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`
2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`
2. Thoroughly test on testnet first
3. Deploy using Clarinet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

## Security Notes

### Implemented Security Features

- **Access Control**: Only contract owner can initialize the pool
- **Balance Validation**: All functions check sufficient balances before execution
- **Slippage Protection**: Maximum slippage limits prevent sandwich attacks
- **Integer Overflow Protection**: Clarity's built-in overflow protection
- **Minimum Liquidity Lock**: Prevents complete pool drainage
- **Input Validation**: All public functions validate input parameters

### Security Considerations

- **Price Impact**: Large trades may experience significant price impact
- **Front-running**: Consider using commit-reveal schemes for sensitive operations
- **Admin Keys**: Contract owner has special privileges for initialization
- **Liquidity Risk**: Low liquidity periods may result in high slippage
- **Smart Contract Risk**: Contract has not been audited; use at your own risk

### Recommended Practices

1. Always specify minimum output amounts to protect against slippage
2. Monitor pool reserves before large trades
3. Test all interactions on testnet first
4. Use appropriate gas limits for complex operations
5. Verify contract addresses before interacting

## Error Codes

- `u100`: Owner only operation
- `u101`: Not token owner
- `u102`: Insufficient balance
- `u103`: Insufficient liquidity
- `u104`: Slippage too high
- `u105`: Invalid amount
- `u106`: Pool not initialized
- `u107`: Pool already initialized
- `u108`: Division by zero

## Contributing

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

## License

This project is licensed under the ISC License.

## Disclaimer

This software is provided "as is" without warranty of any kind. The contract has not been audited and may contain bugs or vulnerabilities. Use at your own risk and never invest more than you can afford to lose.