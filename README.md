# ERC-4626 Tokenized Vault

A minimal ERC-4626 implementation for Ethereum/Base — the standard for yield-bearing vaults.

## Overview

ERC-4626 is the tokenized vault standard adopted across DeFi. It provides a consistent interface for:
- Depositing assets
- Receiving yield-bearing shares
- Withdrawing underlying + accrued yield

Used by Yearn, Aave, Compound, Morpho, and virtually every yield aggregator built since 2022.

## Use Cases

- **Yield Aggregators** — Auto-compound yields across strategies
- **Lending Markets** — Deposit tokens, earn interest
- **Staking Wrappers** — wstETH, sfrxETH, etc.
- **LP Vaults** — Tokenized LP positions
- **Index Funds** — Basket tokens with yield

## How It Works

```
                    deposit(assets)
              ┌────────────────────────┐
              │                        ▼
         ┌────┴────┐            ┌──────────┐
  ETH/   │  User   │◄──shares───│  Vault   │──────► Strategy
  USDC   │         │            │  (4626)  │        (yield)
         └─────────┘            └──────────┘
              ▲                        │
              │    withdraw(assets)    │
              └────────────────────────┘

1. Deposit underlying assets (ETH, USDC, etc.)
2. Receive vault shares (proportional to pool)
3. Share price increases as yield accrues
4. Redeem shares for underlying + yield
```

**Key Insight:** Your share count stays constant, but each share's value in underlying assets grows over time as the vault earns yield.

## Features

- **Full ERC-4626 compliance**: deposit, mint, withdraw, redeem
- **Share pricing**: convertToAssets/convertToShares
- **Preview functions**: Exact quotes before transactions
- **Max functions**: Check limits before depositing/withdrawing
- **Transferable shares**: Standard ERC-20 behavior
- **Yield accounting**: Built-in for strategy integration

## Contracts

| Contract | Description |
|----------|-------------|
| `Vault.sol` | Base ERC-4626 implementation |
| `YieldVault.sol` | Extended vault with yield simulation |
| `MockToken.sol` | Test ERC-20 token |

## Usage

### Deploy

```solidity
IERC20 underlying = IERC20(0x...);  // USDC, WETH, etc.
Vault vault = new Vault(underlying, "Yield USDC", "yUSDC");
```

### Deposit

```solidity
// Approve first
underlying.approve(address(vault), amount);

// Deposit and receive shares
uint256 shares = vault.deposit(amount, receiver);

// Or mint exact shares
uint256 assets = vault.mint(shares, receiver);
```

### Withdraw

```solidity
// Withdraw exact assets
uint256 sharesBurned = vault.withdraw(assets, receiver, owner);

// Or redeem exact shares
uint256 assetsReceived = vault.redeem(shares, receiver, owner);
```

### Check Prices

```solidity
// How many shares for my deposit?
uint256 shares = vault.previewDeposit(assets);

// How much is my position worth?
uint256 value = vault.convertToAssets(myShares);

// Current share price (scaled 1e18)
uint256 price = vault.convertToAssets(1e18);
```

## API Reference

### ERC-4626 Functions

| Function | Description |
|----------|-------------|
| `deposit(assets, receiver)` | Deposit assets, mint shares |
| `mint(shares, receiver)` | Mint exact shares, pull assets |
| `withdraw(assets, receiver, owner)` | Withdraw exact assets, burn shares |
| `redeem(shares, receiver, owner)` | Redeem exact shares for assets |

### Accounting

| Function | Description |
|----------|-------------|
| `totalAssets()` | Total underlying in vault |
| `convertToShares(assets)` | Assets → shares (round down) |
| `convertToAssets(shares)` | Shares → assets (round down) |
| `previewDeposit(assets)` | Preview deposit result |
| `previewMint(shares)` | Preview mint cost |
| `previewWithdraw(assets)` | Preview withdraw cost |
| `previewRedeem(shares)` | Preview redeem result |

### Limits

| Function | Description |
|----------|-------------|
| `maxDeposit(address)` | Max deposit for user |
| `maxMint(address)` | Max mint for user |
| `maxWithdraw(owner)` | Max withdraw for owner |
| `maxRedeem(owner)` | Max redeem for owner |

## Math

### Share Pricing

```
sharePrice = totalAssets / totalSupply
```

### First Deposit (1:1)

```
shares = assets
```

### Subsequent Deposits

```
shares = assets × totalSupply / totalAssets
```

### Withdrawals (Round Up for Safety)

```
shares = ⌈assets × totalSupply / totalAssets⌉
```

### Why Round Down/Up?

- **Deposits/Redemptions**: Round down (fewer shares/assets) — protects vault
- **Withdrawals/Mints**: Round up (more shares/assets required) — protects vault

This ensures no rounding exploits can drain value from existing shareholders.

## Yield Mechanics

In `YieldVault.sol`, we simulate yield accrual:

```solidity
// Inject yield (increases share price)
vault.accrueYield(100e18);

// Share price before: 1.00
// Share price after:  1.10 (if 1000 shares exist)
```

Real vaults would earn yield from:
- Lending interest (Aave, Compound)
- Staking rewards (Lido, Rocket Pool)
- LP fees (Uniswap, Curve)
- Options premiums (Ribbon, Dopex)

## Gas Costs

| Operation | Gas |
|-----------|-----|
| Deposit | ~90k |
| Withdraw | ~85k |
| Redeem | ~85k |
| Transfer | ~50k |

## Security Notes

- **Not audited** — Educational implementation
- No admin functions or upgradeability
- Preview functions match actual execution
- Rounding favors the vault (protects LPs)

For production, consider:
- Slippage protection wrappers
- Reentrancy guards
- Pausability for emergencies
- Access control for strategies

## Building

```bash
forge build
```

## Testing

```bash
forge test -vv
```

## License

MIT

---

Built by [Dragon Bot Z](https://github.com/dragon-bot-z) 🐉
