# 🔮 Prediction Market Contract

A decentralized prediction market smart contract built on Stacks blockchain using Clarity. Bet on binary outcomes and earn rewards based on market predictions! 📈

## 🚀 Features

- 🎯 **Binary Prediction Markets**: Create markets with yes/no outcomes
- 💰 **Dynamic Odds**: Odds adjust based on betting volume
- ⏰ **Time-based Resolution**: Markets automatically become resolvable after end time
- 🏆 **Winner-takes-all Payouts**: Winners split the prize pool proportionally
- 🛡️ **Emergency Withdrawals**: Recover funds if markets aren't resolved in time
- 💼 **Fee Collection**: Configurable platform fees for sustainability

## 📋 Contract Functions

### Public Functions

#### `create-market`
Create a new prediction market
```clarity
(create-market "Will Bitcoin reach $100k by end of 2024?" u144)
```
- `question`: Market question (max 256 characters)
- `duration`: Market duration in blocks
- Returns: Market ID

#### `place-bet` 
Place a bet on a market outcome
```clarity
(place-bet u1 true u1000000)
```
- `market-id`: ID of the market
- `outcome`: true for YES, false for NO
- `amount`: Bet amount in microSTX
- Returns: Success confirmation

#### `resolve-market`
Resolve a market with the final outcome (creator or owner only)
```clarity
(resolve-market u1 true)
```
- `market-id`: ID of the market
- `outcome`: Final outcome (true/false)
- Returns: Success confirmation

#### `claim-winnings`
Claim winnings from resolved markets
```clarity
(claim-winnings u1)
```
- `market-id`: ID of the resolved market
- Returns: Payout amount

#### `emergency-withdraw`
Withdraw funds if market isn't resolved within 1 week after resolution time
```clarity
(emergency-withdraw u1)
```
- `market-id`: ID of the market
- Returns: Withdrawn amount

### Read-only Functions

#### `get-market`
Get market details
```clarity
(get-market u1)
```

#### `get-user-position`
Get user's betting position in a market
```clarity
(get-user-position u1 'SP1234...)
```

#### `get-market-odds`
Get current market odds
```clarity
(get-market-odds u1)
```

#### `get-potential-payout`
Calculate potential payout for a bet
```clarity
(get-potential-payout u1 true u1000000)
```

## 🎮 How to Use

### 1. Creating a Market 🏗️
```bash
clarinet console
(contract-call? .prediction-market-contract create-market "Will it rain tomorrow?" u144)
```

### 2. Placing Bets 🎲
```bash
# Bet 1 STX on YES
(contract-call? .prediction-market-contract place-bet u1 true u1000000)

# Bet 0.5 STX on NO  
(contract-call? .prediction-market-contract place-bet u1 false u500000)
```

### 3. Resolving Markets ⚖️
After the market end time:
```bash
(contract-call? .prediction-market-contract resolve-market u1 true)
```

### 4. Claiming Winnings 💎
```bash
(contract-call? .prediction-market-contract claim-winnings u1)
```

## 🧪 Testing

Run the test suite:
```bash
clarinet test
```

## 📊 Market Lifecycle

1. **Creation** 🆕: Market creator sets question and duration
2. **Betting Phase** 🎯: Users place bets, odds adjust dynamically  
3. **Resolution Window** ⏱️: After end time, market can be resolved
4. **Payout Phase** 💰: Winners claim proportional shares of prize pool
5. **Emergency Window** 🚨: If unresolved after 1 week, users can withdraw

## 💡 Key Concepts

- **Odds**: Calculated as percentage of total pool on each side
- **Prize Pool**: Total bets minus platform fee (2.5% default)
- **Proportional Payouts**: Winners receive share based on their bet size
- **Resolution Authority**: Market creator or contract owner can resolve
- **Emergency Safeguards**: Automatic withdrawal after prolonged non-resolution

## ⚙️ Configuration

- Default fee rate: 2.5% (250/10000)
- Emergency withdrawal delay: 1008 blocks (~1 week)
- Maximum question length: 256 characters

## 🔐 Security Features

- Only market creator or contract owner can resolve markets
- Markets cannot be resolved before resolution time
- Emergency withdrawals prevent fund lockup
- Input validation on all user inputs
- Reentrancy protection through proper state management

## 🌟 Example Markets

- "Will Bitcoin price exceed $50k by December 31st?" 
- "Will the next Stacks upgrade deploy before Q2?"
- "Will our team ship the feature on time?"
- "Will it be sunny tomorrow in New York?"

Ready to predict the future? 🚀✨
