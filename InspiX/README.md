# InspiX - Creative Asset Bonding Protocol

A revolutionary smart contract protocol built on the Stacks blockchain that enables creators to bond STX tokens as commitment to their creative projects while earning inspiration rewards throughout the creation process.

## 🎯 Overview

InspiX introduces a novel approach to creative funding and commitment through asset bonding. Creators stake STX tokens for a specified duration (creation epochs) and earn "inspiration rewards" over time, encouraging sustained creative work while providing economic incentives.

### Key Features

- **Asset Bonding**: Creators bond STX tokens (0.5 - 200M STX) as commitment to creative projects
- **Inspiration Rewards**: Earn ongoing rewards based on bonded amount and time
- **Flexible Creation Periods**: Choose creation epochs from 2-20 (approximately 1-10 months)
- **Penalty System**: Abandonment penalties discourage premature exits
- **Freeze Periods**: Cooldown periods prevent immediate re-bonding
- **Forge Capacity Management**: Global limits ensure sustainable reward distribution

## 🏗️ Contract Architecture

### Constants

| Constant | Value | Description |
|----------|-------|-------------|
| `MIN-BOND-SIZE` | 0.5 STX | Minimum bonding amount |
| `MAX-BOND-SIZE` | 200M STX | Maximum bonding amount |
| `MIN-CREATION-EPOCHS` | 2 | Minimum creation period |
| `MAX-CREATION-EPOCHS` | 20 | Maximum creation period |
| `CREATION-FREEZE-DURATION` | 432 blocks (~72 hours) | Cooldown period after bond completion |

### Data Storage

- **Creator Bonds**: Tracks individual creator bonding information
- **Creation Freeze Periods**: Manages cooldown periods
- **Verified Creators**: Optional creator verification system
- **Forge State**: Global forge status and capacity management

## 🎨 Core Concepts

### Bonding Process

1. **Initiate Bond**: Creator bonds STX for chosen epoch duration
2. **Earn Inspiration**: Collect rewards based on bonded amount over time
3. **Complete Creation**: Release bond after creation period ends
4. **Freeze Period**: Temporary cooldown before next bonding cycle

### Inspiration Rewards

Inspiration rewards are calculated as:
```
Inspiration Rate = (Bonded Amount × Inspiration Multiplier) ÷ 10000
Pending Rewards = Inspiration Rate × Blocks Since Last Collection
```

Default inspiration multiplier: 1.10x (110/100)

### Creation Epochs

Each epoch represents approximately 2,016 blocks (~2 weeks on Stacks). Creators can choose:
- **Short Projects**: 2-5 epochs (1-2.5 months)
- **Medium Projects**: 6-12 epochs (3-6 months)
- **Long Projects**: 13-20 epochs (6.5-10 months)

## 📚 Functions Reference

### Public Functions (Creator Actions)

#### `initiate-bond`
```clarity
(define-public (initiate-bond (amount uint) (epochs uint)))
```
Starts a new creative bonding period.

**Parameters:**
- `amount`: STX amount to bond (in microSTX)
- `epochs`: Creation duration in epochs (2-20)

**Requirements:**
- Forge must be active
- No existing active bond
- Not in freeze period
- Sufficient STX balance
- Valid amount and epoch parameters
- Forge has available capacity

#### `collect-inspiration`
```clarity
(define-public (collect-inspiration))
```
Claims accumulated inspiration rewards.

**Requirements:**
- Active bond exists
- Positive pending rewards available

#### `complete-creation`
```clarity
(define-public (complete-creation))
```
Completes creation period and releases bonded assets.

**Requirements:**
- Active bond exists
- Creation period has ended
- Automatically collects pending inspiration

#### `abandon-creation`
```clarity
(define-public (abandon-creation))
```
Exits bonding early with penalty.

**Effects:**
- 16.7% abandonment penalty applied
- Extended freeze period activated
- Remaining assets returned

### Read-Only Functions

#### `get-creator-bond`
```clarity
(define-read-only (get-creator-bond (artist principal)))
```
Returns complete bond information for a creator.

#### `calculate-inspiration-rewards`
```clarity
(define-read-only (calculate-inspiration-rewards (artist principal)))
```
Calculates pending inspiration rewards.

#### `is-in-creation-freeze`
```clarity
(define-read-only (is-in-creation-freeze (artist principal)))
```
Checks if creator is in cooldown period.

#### `get-forge-availability`
```clarity
(define-read-only (get-forge-availability))
```
Returns remaining forge capacity.

### Admin Functions (Forge Master Only)

#### `toggle-forge-status`
Enables/disables the forge for maintenance.

#### `update-forge-capacity`
Adjusts total forge capacity.

#### `update-inspiration-multiplier`
Modifies inspiration reward rates (0.8x - 3.0x range).

#### `verify-creator` / `unverify-creator`
Manages creator verification status.

## 💡 Usage Examples

### Basic Bonding Workflow

```clarity
;; 1. Check forge availability
(get-forge-availability) ;; Returns available capacity

;; 2. Initiate a 6-epoch bond with 10 STX
(contract-call? .nftforge initiate-bond u10000000 u6)

;; 3. Check bond status
(contract-call? .nftforge get-creator-bond 'ST1CREATOR...)

;; 4. Collect inspiration rewards periodically
(contract-call? .nftforge collect-inspiration)

;; 5. Complete creation after epoch period
(contract-call? .nftforge complete-creation)
```

### Calculating Potential Rewards

```clarity
;; Check pending inspiration rewards
(contract-call? .nftforge calculate-inspiration-rewards 'ST1CREATOR...)

;; Check if in freeze period
(contract-call? .nftforge is-in-creation-freeze 'ST1CREATOR...)
```

## 💰 Economics

### Bonding Economics

| Bond Amount | Monthly Inspiration* | 6-Month Total* |
|-------------|---------------------|----------------|
| 1 STX | ~0.0055 STX | ~0.033 STX |
| 10 STX | ~0.055 STX | ~0.33 STX |
| 100 STX | ~0.55 STX | ~3.3 STX |
| 1,000 STX | ~5.5 STX | ~33 STX |

*Approximate values based on 1.10x multiplier and 2,016 blocks/epoch

### Penalty Structure

- **Abandonment Penalty**: 16.7% of bonded amount
- **Freeze Duration**: 72 hours after completion/abandonment
- **Early Exit**: Available anytime with penalty

### Forge Economics

- **Total Capacity**: 1 billion STX maximum
- **Inspiration Source**: Generated through contract mechanisms
- **Sustainability**: Capacity management ensures long-term viability

## ⚠️ Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u300 | `ERR-PERMISSION-DENIED` | Admin function access denied |
| u301 | `ERR-BOND-EXISTS` | Creator already has active bond |
| u302 | `ERR-NO-ACTIVE-BOND` | No active bond found |
| u303 | `ERR-INVALID-BOND-SIZE` | Bond amount outside valid range |
| u304 | `ERR-BALANCE-TOO-LOW` | Insufficient STX balance |
| u305 | `ERR-FORGE-OFFLINE` | Forge is currently inactive |
| u306 | `ERR-INVALID-EPOCHS` | Epoch count outside valid range |
| u307 | `ERR-FORGE-CAPACITY-EXCEEDED` | Insufficient forge capacity |
| u308 | `ERR-CREATION-FREEZE` | Creator in cooldown period |

## 🚀 Deployment

### Prerequisites

- Stacks blockchain access
- Clarity CLI or Clarinet
- STX tokens for deployment

### Deployment Steps

1. **Compile Contract**
   ```bash
   clarinet check
   ```

2. **Deploy to Testnet**
   ```bash
   clarinet deploy --testnet
   ```

3. **Verify Deployment**
   ```bash
   clarinet call-read-only .nftforge is-forge-active
   ```

### Post-Deployment Configuration

```clarity
;; Set initial forge parameters (forge master only)
(contract-call? .nftforge update-forge-capacity u1000000000000000)
(contract-call? .nftforge update-inspiration-multiplier u110)
```

## 🔒 Security Considerations

### Audit Recommendations

- **Access Control**: All admin functions properly restricted to forge master
- **Arithmetic Safety**: Protected against overflow/underflow
- **State Management**: Consistent state updates across all operations
- **Reentrancy**: Protected through proper state checks

### Known Limitations

- **Inspiration Source**: Contract must maintain STX balance for rewards
- **Block Time Variance**: Reward calculations assume consistent block times
- **Capacity Management**: Requires active monitoring by forge master

### Best Practices

1. **Gradual Deployment**: Start with lower capacity limits
2. **Regular Monitoring**: Track forge utilization and reward distribution
3. **Parameter Tuning**: Adjust inspiration multipliers based on usage
4. **Emergency Controls**: Use toggle-forge-status for maintenance

## 🤝 Contributing

This contract is part of the NFTForge ecosystem. For contributions, improvements, or bug reports, please follow standard Clarity development practices and ensure thorough testing.

### Development Workflow

1. Fork and clone repository
2. Set up Clarinet development environment
3. Write comprehensive tests
4. Submit pull request with detailed description