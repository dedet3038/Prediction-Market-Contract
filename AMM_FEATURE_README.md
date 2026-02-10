# Automated Market Maker (AMM) Liquidity Pools

## Quick Start

### What is This?

An AMM system that enables continuous trading on prediction markets through liquidity pools. Users can provide liquidity to earn fees, and traders can swap outcomes without waiting for counterparties.

### How It Works

1. **Pool Creation**: Market creator deposits equal amounts of YES and NO reserves
2. **Liquidity Provision**: Users deposit reserves and receive LP shares
3. **Trading**: Traders swap outcomes using constant product formula
4. **Fee Collection**: Liquidity providers earn fees from every trade
5. **Withdrawal**: Providers burn LP shares to withdraw proportional reserves

## Core Concepts

### Constant Product Formula

The AMM maintains: `(yes-reserve + input) * (no-reserve - output) = constant`

This ensures:
- Prices adjust based on supply/demand
- Larger trades have more slippage
- Liquidity providers are protected from extreme moves

### LP Shares

Represent ownership stake in the pool:
- Minted when liquidity is added
- Burned when liquidity is removed
- Proportional to pool reserves
- Entitle holder to share of fees

### Fee Mechanism

- Configurable per-pool (0-10% in basis points)
- Applied to input amount before swap
- Accrues to liquidity providers
- Incentivizes liquidity provision

## API Reference

### Public Functions

#### create-liquidity-pool
```clarity
(create-liquidity-pool market-id initial-yes-amount initial-no-amount pool-fee-rate)
→ (ok pool-id) | (err error-code)
```

Creates new AMM pool for a market.

**Parameters:**
- `market-id`: Target market (must exist)
- `initial-yes-amount`: YES reserve (must be > 0)
- `initial-no-amount`: NO reserve (must be > 0)
- `pool-fee-rate`: Fee in basis points (0-1000)

**Returns:** Pool ID or error

#### add-liquidity
```clarity
(add-liquidity pool-id yes-amount no-amount)
→ (ok shares-minted) | (err error-code)
```

Deposits liquidity and mints LP shares.

**Parameters:**
- `pool-id`: Target pool (must exist)
- `yes-amount`: YES reserve deposit (must be > 0)
- `no-amount`: NO reserve deposit (must be > 0)

**Returns:** LP shares minted or error

#### remove-liquidity
```clarity
(remove-liquidity pool-id shares-to-remove)
→ (ok total-withdrawn) | (err error-code)
```

Burns LP shares and withdraws proportional reserves.

**Parameters:**
- `pool-id`: Target pool (must exist)
- `shares-to-remove`: Shares to burn (must be > 0 and ≤ balance)

**Returns:** Total STX withdrawn or error

#### swap-in-pool
```clarity
(swap-in-pool pool-id input-outcome input-amount min-output)
→ (ok output-amount) | (err error-code)
```

Executes trade using AMM formula.

**Parameters:**
- `pool-id`: Target pool (must exist)
- `input-outcome`: true for YES, false for NO
- `input-amount`: Amount to swap (must be > 0)
- `min-output`: Minimum acceptable output (slippage protection)

**Returns:** Output amount or error

### Read-Only Functions

#### get-liquidity-pool
```clarity
(get-liquidity-pool pool-id)
→ (some {market-id, creator, yes-reserve, no-reserve, total-shares, fee-rate}) | none
```

Returns complete pool state.

#### get-provider-shares
```clarity
(get-provider-shares pool-id provider)
→ (ok shares) | (err error-code)
```

Returns LP share balance for provider.

#### get-pool-price
```clarity
(get-pool-price pool-id)
→ (ok price-in-basis-points) | (err error-code)
```

Returns YES outcome price (0-10000).

#### get-swap-output
```clarity
(get-swap-output pool-id input-outcome input-amount)
→ (ok output-amount) | (err error-code)
```

Previews swap output before execution.

## Error Codes

| Code | Name | Meaning |
|------|------|---------|
| u101 | ERR_MARKET_NOT_FOUND | Market or pool doesn't exist |
| u102 | ERR_MARKET_CLOSED | Market has ended |
| u105 | ERR_INSUFFICIENT_FUNDS | Insufficient balance or slippage exceeded |
| u107 | ERR_NO_POSITION | Provider has no shares |
| u109 | ERR_INVALID_AMOUNT | Invalid input amounts |

## Examples

### Create Pool
```clarity
(contract-call? .prediction-market-contract create-liquidity-pool
  u1 u1000000 u1000000 u50)
```

### Swap
```clarity
(contract-call? .prediction-market-contract swap-in-pool
  u1 true u100000 u95000)
```

### Add Liquidity
```clarity
(contract-call? .prediction-market-contract add-liquidity
  u1 u100000 u100000)
```

### Remove Liquidity
```clarity
(contract-call? .prediction-market-contract remove-liquidity
  u1 u50000)
```

## Key Features

✅ **Continuous Liquidity**: Markets always have trading liquidity
✅ **Efficient Pricing**: Constant product formula ensures fair prices
✅ **Fee Incentives**: Liquidity providers earn from every trade
✅ **Slippage Protection**: Minimum output prevents unfavorable trades
✅ **Proportional Accounting**: Fair share distribution
✅ **Backward Compatible**: Zero impact on existing functions

## Security

- All transfers use `try!` for error handling
- Slippage protection prevents sandwich attacks
- Share-based accounting prevents rounding exploits
- Market validation ensures pools only for valid markets
- Input validation on all parameters

## Performance

- O(1) pool creation
- O(1) liquidity operations
- O(1) swap execution
- O(1) price queries
- No loops or recursion

## Limitations

- Pools are market-specific (one pool per market)
- Fee rate is immutable after pool creation
- Minimum amounts enforced (> 0)
- Slippage protection required for swaps

## Future Enhancements

- Multi-outcome pools (n-ary markets)
- Dynamic fee adjustment
- Pool migration between markets
- Liquidity mining rewards
- Advanced pricing curves

## Support

For issues or questions:
1. Check USAGE_EXAMPLES.md for common patterns
2. Review AMM_CODE_REFERENCE.md for technical details
3. See COMPLETE_AMM_CODE.md for full implementation

