# AMM Liquidity Pool - Complete Code Reference

## Data Structures

### Liquidity Pool Map
```clarity
(define-map liquidity-pools uint {
    market-id: uint,           ;; Associated market
    creator: principal,        ;; Pool creator
    yes-reserve: uint,         ;; YES outcome reserve
    no-reserve: uint,          ;; NO outcome reserve
    total-shares: uint,        ;; Total LP shares issued
    fee-rate: uint             ;; Fee in basis points (0-1000)
})
```

### LP Share Tracking
```clarity
(define-map liquidity-provider-shares {pool-id: uint, provider: principal} uint)
```

### Pool Counter
```clarity
(define-data-var liquidity-pool-counter uint u0)
```

## Public Functions

### create-liquidity-pool
Initializes a new AMM pool for a market.

**Validations:**
- Market must exist
- Initial amounts must be positive
- Fee rate must not exceed 1000 basis points
- Market must not be closed

**State Changes:**
- Creates pool entry in liquidity-pools map
- Allocates initial LP shares to creator
- Increments pool counter
- Transfers initial liquidity from creator

### add-liquidity
Deposits liquidity and mints proportional LP shares.

**Validations:**
- Pool must exist
- Deposit amounts must be positive

**Calculation:**
```
new-shares = (deposit-amount * current-total-shares) / current-reserves
```

**State Changes:**
- Updates pool reserves
- Increases total shares
- Mints shares to provider
- Transfers liquidity from provider

### remove-liquidity
Burns LP shares and withdraws proportional reserves.

**Validations:**
- Pool must exist
- Provider must have shares
- Shares to remove must be positive and not exceed balance

**Calculation:**
```
yes-out = (shares * yes-reserve) / total-shares
no-out = (shares * no-reserve) / total-shares
```

**State Changes:**
- Decreases pool reserves
- Burns shares from provider
- Reduces total shares
- Transfers liquidity to provider

### swap-in-pool
Executes a trade using constant product formula.

**Validations:**
- Pool must exist
- Input amount must be positive
- Output must meet minimum threshold

**Calculation:**
```
fee = (input * fee-rate) / 10000
input-after-fee = input - fee
output = (input-after-fee * output-reserve) / (input-reserve + input-after-fee)
```

**State Changes:**
- Updates pool reserves
- Transfers input from trader
- Transfers output to trader

## Read-Only Functions

### get-liquidity-pool
Returns complete pool state or error.

### get-provider-shares
Returns LP share balance for provider (defaults to 0).

### get-pool-price
Returns YES outcome price in basis points (0-10000).

**Formula:**
```
price = (yes-reserve * 10000) / (yes-reserve + no-reserve)
```

### get-swap-output
Previews output amount for a hypothetical swap.

**Returns:** Expected output amount after fees.

## Error Codes

- `ERR_MARKET_NOT_FOUND (u101)`: Market or pool doesn't exist
- `ERR_MARKET_CLOSED (u102)`: Market has ended
- `ERR_INVALID_AMOUNT (u109)`: Invalid input amounts
- `ERR_INSUFFICIENT_FUNDS (u105)`: Insufficient balance or slippage exceeded
- `ERR_NO_POSITION (u107)`: Provider has no shares

## Key Formulas

### Constant Product
```
(yes-reserve + input-after-fee) * (no-reserve - output) = yes-reserve * no-reserve
```

### LP Share Calculation
```
shares = (liquidity-provided * total-shares) / total-reserves
```

### Price Discovery
```
price = yes-reserve / (yes-reserve + no-reserve)
```

## Integration Points

- Works with existing `place-bet` function
- Compatible with market resolution
- Independent of category system
- No modifications to existing functions required

