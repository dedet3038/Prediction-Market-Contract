# AMM Liquidity Pool - Usage Examples

## Scenario: Creating and Using an AMM Pool

### Step 1: Create a Market

```clarity
(contract-call? .prediction-market-contract create-market
  "Will Bitcoin reach $100k by end of 2025?"
  u1
  u52560)
```

Returns: `(ok u1)` - Market ID 1 created

### Step 2: Bootstrap Liquidity Pool

Market creator deposits initial liquidity to create an AMM pool:

```clarity
(contract-call? .prediction-market-contract create-liquidity-pool
  u1                    ;; market-id
  u1000000              ;; initial-yes-amount (1M STX)
  u1000000              ;; initial-no-amount (1M STX)
  u50)                  ;; pool-fee-rate (0.5% = 50 basis points)
```

Returns: `(ok u1)` - Pool ID 1 created

**State After:**
- Pool has 1M STX in YES reserve
- Pool has 1M STX in NO reserve
- Creator receives 2M LP shares
- Current price: 50% (5000 basis points)

### Step 3: Trader Executes Swap

Trader believes YES outcome is underpriced and swaps NO for YES:

```clarity
(contract-call? .prediction-market-contract swap-in-pool
  u1                    ;; pool-id
  false                 ;; input-outcome (trading NO)
  u100000               ;; input-amount (100k STX)
  u95000)               ;; min-output (slippage protection)
```

**Calculation:**
- Fee: 100,000 * 50 / 10,000 = 500 STX
- Input after fee: 100,000 - 500 = 99,500 STX
- Output: (99,500 * 1,000,000) / (1,000,000 + 99,500) ≈ 90,498 STX

Returns: `(ok u90498)` - Trader receives ~90,498 YES tokens

**Pool State After:**
- YES reserve: 1,000,000 - 90,498 = 909,502 STX
- NO reserve: 1,000,000 + 99,500 = 1,099,500 STX
- New price: ~45.3% (4530 basis points)

### Step 4: Check Pool Price

```clarity
(contract-call? .prediction-market-contract get-pool-price u1)
```

Returns: `(ok u4530)` - YES outcome now priced at 45.3%

### Step 5: Preview Swap Output

Before executing, trader previews potential output:

```clarity
(contract-call? .prediction-market-contract get-swap-output
  u1                    ;; pool-id
  true                  ;; input-outcome (trading YES)
  u50000)               ;; input-amount
```

Returns: `(ok u54321)` - Estimated output for 50k STX input

### Step 6: Add Liquidity

New liquidity provider joins the pool:

```clarity
(contract-call? .prediction-market-contract add-liquidity
  u1                    ;; pool-id
  u100000               ;; yes-amount
  u110000)              ;; no-amount
```

**Calculation:**
- Current reserves: 909,502 YES + 1,099,500 NO = 2,009,002 total
- Deposit: 100,000 + 110,000 = 210,000
- New shares: (210,000 * 2,009,002) / 2,009,002 ≈ 210,000

Returns: `(ok u210000)` - Provider receives 210k LP shares

### Step 7: Check Provider Shares

```clarity
(contract-call? .prediction-market-contract get-provider-shares
  u1
  'SP2JXKMH002ULC4GASRRWF4ZK07HH464Y37FSTMH)
```

Returns: `(ok u210000)` - Provider owns 210k shares

### Step 8: Remove Liquidity

Provider decides to exit position:

```clarity
(contract-call? .prediction-market-contract remove-liquidity
  u1                    ;; pool-id
  u100000)              ;; shares-to-remove
```

**Calculation:**
- Total shares: 2,210,000
- Withdrawal ratio: 100,000 / 2,210,000 ≈ 4.52%
- YES out: 909,502 * 4.52% ≈ 41,110 STX
- NO out: 1,099,500 * 4.52% ≈ 49,695 STX
- Total: ≈ 90,805 STX

Returns: `(ok u90805)` - Provider receives ~90,805 STX

### Step 9: Query Pool State

```clarity
(contract-call? .prediction-market-contract get-liquidity-pool u1)
```

Returns:
```clarity
(ok {
  market-id: u1,
  creator: 'SP1CREATOR...,
  yes-reserve: u868392,
  no-reserve: u1149195,
  total-shares: u2110000,
  fee-rate: u50
})
```

## Key Insights

### Fee Collection
- Fees accumulate in pool reserves
- Liquidity providers benefit from fee accrual
- Example: 0.5% fee on $100k trade = $500 to providers

### Price Impact
- Larger trades cause more price movement
- Slippage increases with trade size
- Balanced pools (50/50) have minimal slippage

### LP Returns
- Returns depend on trading volume
- Higher volume = higher fee collection
- Impermanent loss occurs if prices diverge significantly

### Slippage Protection
- Always set min-output to protect against unfavorable prices
- Prevents sandwich attacks
- Example: If expecting 90k output, set min-output to 85k (5% slippage)

## Error Scenarios

### Insufficient Liquidity
```clarity
(contract-call? .prediction-market-contract swap-in-pool
  u1
  true
  u10000000             ;; Very large trade
  u9000000)             ;; Unrealistic min-output
```

Returns: `(err u105)` - ERR_INSUFFICIENT_FUNDS (slippage exceeded)

### Invalid Pool
```clarity
(contract-call? .prediction-market-contract get-liquidity-pool u999)
```

Returns: `none` - Pool doesn't exist

### Insufficient Shares
```clarity
(contract-call? .prediction-market-contract remove-liquidity
  u1
  u999999999)           ;; More than provider owns
```

Returns: `(err u105)` - ERR_INSUFFICIENT_FUNDS

