# QuestForge - Blockchain Adventure Task System

## 🎮 Overview

QuestForge is a blockchain-based gamified task completion system built on the Stacks blockchain using Clarity smart contracts. Players (adventurers) complete quests by staking STX tokens, earn glory points, form parties, and compete for legendary status in a decentralized gaming ecosystem.

## 📋 Table of Contents

- [Features](#features)
- [Contract Architecture](#contract-architecture)
- [Getting Started](#getting-started)
- [Core Mechanics](#core-mechanics)
- [Functions Reference](#functions-reference)
- [Token Economics](#token-economics)
- [Error Codes](#error-codes)
- [Security Considerations](#security-considerations)

## ✨ Features

### Core Features
- **Quest Completion System**: Stake STX to complete quests and earn glory points
- **Glory Point Token**: Fungible token economy for in-game rewards
- **Legendary Status**: Achieve legendary rank by accumulating sufficient glory
- **Quest Chains**: Build consecutive quest streaks for additional rewards
- **Dynamic Difficulty**: Guild master can adjust quest requirements

### New Enhanced Features
- **Power-Up System**: Consume glory points for temporary boosts with cooldown mechanics
- **Party System**: Create cooperative adventuring parties (up to 5 members)
- **Reward Distribution**: Party leaders can distribute rewards among members
- **Leaderboard Rankings**: Track and compare adventurer performance

## 🏗️ Contract Architecture

### Data Structures

#### Data Variables
```clarity
quest-difficulty: uint          // Minimum STX required per quest
realm-glory: uint              // Total glory accumulated in the realm
adventurer-count: uint         // Number of unique adventurers
realm-status: bool             // Whether realm is open for questing
quest-sequence: uint           // Total number of completed quests
party-counter: uint            // Total number of parties created
```

#### Maps

**adventurer-stats**
```clarity
{
  glory-earned: uint           // Total glory points earned
  quests-done: uint           // Total quests completed
  last-quest: uint            // Block height of last quest
  legendary-claimed: bool     // Whether legendary status achieved
  quest-chain: uint           // Current consecutive quest streak
}
```

**quest-history**
```clarity
{
  hero: principal             // Address of the adventurer
  reward: uint               // STX amount staked
  completed-at: uint         // Block height of completion
  trophy-id: uint            // Unique trophy identifier
  quest-type: (optional string-ascii 64)  // Quest category
}
```

**party-roster**
```clarity
{
  leader: principal          // Party leader address
  members: (list 5 principal) // List of party members
  created-at: uint          // Block height of party creation
  total-glory: uint         // Total glory earned by party
}
```

**powerup-tracker**
```clarity
principal => uint           // Maps adventurer to last powerup block height
```

**adventurer-party**
```clarity
principal => uint          // Maps adventurer to their party ID
```

### Constants

| Constant | Value | Description |
|----------|-------|-------------|
| `legendary-requirement` | 7 | Multiplier for legendary status requirement |
| `glory-multiplier` | 20 | Divisor for legendary bonus glory |
| `daily-reset` | 144 | Blocks before quest chain resets (~24 hours) |
| `powerup-cooldown` | 72 | Blocks between power-up activations (~12 hours) |
| `max-party-size` | 5 | Maximum members in a party |

## 🚀 Getting Started

### Prerequisites
- Stacks blockchain node or access to testnet/mainnet
- Stacks wallet with STX tokens
- Clarity CLI for local testing

### Deployment

1. Clone the repository:
```bash
git clone repo
cd repo
```

2. Deploy to testnet:
```bash
clarinet deploy --testnet
```

3. Verify deployment:
```bash
clarinet check
```

### Initial Setup

The contract deployer becomes the `guild-master` with administrative privileges:
- Set initial quest difficulty
- Toggle realm open/closed status
- Withdraw accumulated STX

## 🎯 Core Mechanics

### Quest Completion Flow

1. **Stake STX**: Adventurer calls `complete-quest` with STX >= quest-difficulty
2. **Progress Tracking**: Contract updates adventurer stats and quest chain
3. **Glory Minting**: Equal amount of glory points minted to adventurer
4. **History Recording**: Quest details stored in quest-history map
5. **Realm Stats**: Global statistics updated

### Quest Chain System

- Complete quests within `daily-reset` blocks (144 blocks ≈ 24 hours)
- Each consecutive quest increases `quest-chain` counter
- Breaking the chain (waiting too long) resets counter to 1
- Quest chains contribute to leaderboard rankings

### Legendary Status

**Requirements:**
- Total glory earned ≥ `quest-difficulty × legendary-requirement`
- Example: If difficulty is 250,000 STX, need 1,750,000 glory points

**Rewards:**
- One-time bonus: `glory-earned / glory-multiplier` additional glory points
- Legendary badge (cannot be claimed twice)
- Enhanced leaderboard ranking

## 📚 Functions Reference

### Public Functions

#### `complete-quest`
Complete a quest by staking STX tokens.

```clarity
(complete-quest (reward uint) (quest-type (optional (string-ascii 64))))
```

**Parameters:**
- `reward`: Amount of STX to stake (must be ≥ quest-difficulty)
- `quest-type`: Optional quest category label

**Returns:** `(ok true)` on success

**Errors:**
- `ERR-REALM-CLOSED`: Realm is currently closed
- `ERR-NULL-QUEST`: Reward must be greater than 0
- `ERR-QUEST-TOO-EASY`: Reward below minimum difficulty

---

#### `claim-legendary-status`
Claim legendary status and receive bonus glory points.

```clarity
(claim-legendary-status)
```

**Requirements:**
- Total glory earned ≥ difficulty × 7
- Legendary status not already claimed

**Returns:** `(ok true)` on success

**Errors:**
- `ERR-WEAK-ADVENTURER`: Insufficient glory earned
- `ERR-LEGENDARY-OBTAINED`: Already claimed legendary status

---

#### `activate-powerup` ⭐ NEW
Consume glory points for a temporary power-up with cooldown.

```clarity
(activate-powerup (glory-cost uint))
```

**Parameters:**
- `glory-cost`: Amount of glory points to burn

**Requirements:**
- Sufficient glory point balance
- Cooldown period (72 blocks) must have elapsed since last use

**Returns:** 
```clarity
(ok {activated: true, cooldown-until: uint})
```

**Errors:**
- `ERR-INSUFFICIENT-GLORY`: Not enough glory points
- `ERR-COOLDOWN-ACTIVE`: Cooldown period not yet elapsed

---

#### `create-party` ⭐ NEW
Create an adventuring party for cooperative quests.

```clarity
(create-party (members (list 5 principal)))
```

**Parameters:**
- `members`: List of up to 5 principal addresses (including leader)

**Requirements:**
- Caller not already in a party
- Member count ≤ 5

**Returns:** `(ok party-id)` - unique party identifier

**Errors:**
- `ERR-PARTY-FULL`: Too many members specified
- `ERR-EXECUTION-ERROR`: Caller already in a party

---

#### `distribute-party-rewards` ⭐ NEW
Distribute glory points among party members (leader only).

```clarity
(distribute-party-rewards (party-id uint) (total-reward uint))
```

**Parameters:**
- `party-id`: Party identifier
- `total-reward`: Total glory points to distribute

**Requirements:**
- Caller must be party leader
- Party must exist

**Returns:**
```clarity
(ok {distributed: true, per-member: uint, total: uint})
```

**Errors:**
- `ERR-NOT-PARTY-LEADER`: Caller is not the party leader
- `ERR-NO-RECORD`: Party does not exist

---

#### `get-leaderboard-rank` ⭐ NEW
Calculate comprehensive leaderboard ranking for an adventurer.

```clarity
(get-leaderboard-rank (hero principal))
```

**Parameters:**
- `hero`: Adventurer's principal address

**Returns:**
```clarity
(ok {
  hero: principal,
  glory-earned: uint,
  quests-completed: uint,
  current-chain: uint,
  legendary-status: bool,
  rank-score: uint  // Composite score for rankings
})
```

**Rank Score Calculation:**
- Base: glory earned
- Bonus: quests × 1,000
- Bonus: quest chain × 500

---

### Administrative Functions (Guild Master Only)

#### `set-difficulty`
Adjust the minimum STX required for quest completion.

```clarity
(set-difficulty (new-difficulty uint))
```

---

#### `toggle-realm`
Open or close the realm for questing.

```clarity
(toggle-realm)
```

---

#### `guild-withdrawal`
Withdraw accumulated STX from the contract.

```clarity
(guild-withdrawal (treasure uint))
```

---

### Read-Only Functions

#### `hero-profile`
Retrieve complete stats for an adventurer.

```clarity
(hero-profile (hero principal))
```

---

#### `quest-info`
Get details of a specific quest by ID.

```clarity
(quest-info (id uint))
```

---

#### `realm-statistics`
View overall realm statistics.

```clarity
(realm-statistics)
```

**Returns:**
```clarity
{
  total-glory: uint,
  adventurers: uint,
  difficulty: uint,
  open: bool,
  total-quests: uint
}
```

---

#### `get-party-info`
Retrieve party details by party ID.

```clarity
(get-party-info (party-id uint))
```

---

#### `get-powerup-cooldown`
Check power-up cooldown status for an adventurer.

```clarity
(get-powerup-cooldown (hero principal))
```

**Returns:**
```clarity
{
  last-activation: uint,
  blocks-remaining: uint
}
```

---

#### `get-glory-balance`
Check an adventurer's glory point balance.

```clarity
(get-glory-balance (hero principal))
```

---

## 💰 Token Economics

### Glory Points (Fungible Token)

**Earning Mechanisms:**
1. **Quest Completion**: 1:1 ratio with STX staked
2. **Legendary Bonus**: glory-earned / 20 (one-time)
3. **Party Rewards**: Distributed by party leaders

**Burning Mechanisms:**
1. **Power-Up Activation**: Player-chosen amounts

**Use Cases:**
- Activate temporary power-ups
- Demonstrate achievement and status
- Future governance or special features

### STX Flow

**Inflow:**
- Quest completion stakes (locked in contract)

**Outflow:**
- Guild master withdrawals (administrative)

## ⚠️ Error Codes

| Code | Name | Description |
|------|------|-------------|
| u400 | `ERR-FORBIDDEN` | Unauthorized access attempt |
| u401 | `ERR-QUEST-TOO-EASY` | Reward below minimum difficulty |
| u402 | `ERR-INVALID-ADVENTURER` | Invalid adventurer reference |
| u403 | `ERR-LEGENDARY-OBTAINED` | Legendary already claimed |
| u404 | `ERR-REALM-CLOSED` | Realm not accepting quests |
| u405 | `ERR-EXECUTION-ERROR` | General execution failure |
| u406 | `ERR-WEAK-ADVENTURER` | Insufficient stats for action |
| u407 | `ERR-NO-RECORD` | Requested data not found |
| u408 | `ERR-NULL-QUEST` | Invalid zero value provided |
| u409 | `ERR-COOLDOWN-ACTIVE` | Action still on cooldown |
| u410 | `ERR-INSUFFICIENT-GLORY` | Not enough glory points |
| u411 | `ERR-PARTY-FULL` | Party size exceeded |
| u412 | `ERR-NOT-PARTY-LEADER` | Action requires party leader |

## 🔒 Security Considerations

### Access Control
- **Guild Master**: Set at deployment, controls difficulty, realm status, and withdrawals
- **Party Leaders**: Only party creators can distribute rewards
- **Adventurers**: Can only modify their own stats through gameplay

### Economic Security
- **Minimum Quest Difficulty**: Prevents spam/dust attacks
- **Cooldown Periods**: Prevents power-up abuse
- **One-Time Legendary**: Prevents double-claiming bonuses
- **Realm Toggle**: Emergency pause mechanism

### Best Practices
1. Always check realm status before transactions
2. Verify sufficient balances before actions
3. Monitor cooldown periods for power-ups
4. Party leaders should verify member addresses before creation

## 🎮 Example Usage

### Complete a Quest
```clarity
(contract-call? .questforge complete-quest u300000 (some "dragon-slaying"))
```

### Claim Legendary Status
```clarity
(contract-call? .questforge claim-legendary-status)
```

### Create a Party
```clarity
(contract-call? .questforge create-party 
  (list 'SP123...ABC 'SP456...DEF 'SP789...GHI))
```

### Activate Power-Up
```clarity
(contract-call? .questforge activate-powerup u50000)
```

### Check Your Stats
```clarity
(contract-call? .questforge hero-profile tx-sender)
```

### View Leaderboard Rank
```clarity
(contract-call? .questforge get-leaderboard-rank tx-sender)
```

## 🛠️ Development

### Testing
```bash
clarinet test
```

### Local Development
```bash
clarinet console
```

### Deploy to Testnet
```bash
clarinet deploy --testnet
```
