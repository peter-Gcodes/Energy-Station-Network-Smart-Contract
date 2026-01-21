# Energy Station Network Smart Contract

A decentralized energy distribution platform built on the Stacks blockchain that enables peer-to-peer energy transactions between station operators and users.

## Overview

This smart contract manages a network of energy stations where operators can register charging/power stations, set their own rates, and serve users who pay for energy consumption. The platform includes a reward system for users and collects a small platform fee on transactions.

## Key Features

### For Station Operators
- **Register Energy Stations**: Create and list energy stations with custom pricing and capacity
- **Dynamic Pricing**: Update rates per unit at any time
- **Status Control**: Enable/disable stations based on availability
- **Revenue Tracking**: Monitor accumulated earnings from transactions
- **Withdrawal System**: Extract earnings at any time

### For Users
- **Prepaid System**: Deposit funds before using energy stations
- **Session-Based Charging**: Start and end power sessions with automatic billing
- **Reward Points**: Earn 10% back in rewards on every transaction (configurable)
- **Redemption**: Convert reward points back to usable balance
- **Station Ratings**: Rate stations from 1-5 stars to help others

### Platform Features
- **Service Fee**: 5% platform fee on transactions (configurable by owner)
- **Transparent Pricing**: All rates visible on-chain
- **Review System**: Aggregated ratings with average scores

## Contract Architecture

### Data Structures

#### Energy Stations
```clarity
{
  owner: principal,
  location: string (max 100 chars),
  price-per-unit: uint,
  max-capacity: uint,
  is-active: bool,
  total-revenue: uint
}
```

#### Power Sessions
```clarity
{
  station-id: uint,
  user: principal,
  start-time: uint (block height),
  end-time: optional uint,
  units-consumed: uint,
  total-cost: uint,
  is-active: bool
}
```

## Main Functions

### Station Management

**`register-station`**
- Registers a new energy station
- Parameters: location, price-per-unit, max-capacity
- Returns: station-id

**`update-station-price`**
- Updates pricing for a station (owner only)
- Parameters: station-id, new-price

**`toggle-station-status`**
- Enables/disables a station (owner only)
- Parameters: station-id

### User Operations

**`deposit-funds`**
- Adds STX to user's balance for charging sessions
- Parameters: amount
- Transfers STX to contract

**`start-session`**
- Initiates a charging session at a station
- Parameters: station-id
- Returns: session-id

**`end-session`**
- Completes a session and processes payment
- Parameters: session-id, units-consumed
- Automatically calculates cost, deducts from balance, pays station owner, awards rewards

**`redeem-rewards`**
- Converts reward points to usable balance
- Parameters: points amount

**`rate-station`**
- Submits a rating for a station (1-5 stars)
- Parameters: station-id, stars

### Station Owner Operations

**`withdraw-revenue`**
- Extracts earnings from a station
- Parameters: station-id, amount
- Only callable by station owner

### Admin Functions

**`set-reward-rate`**
- Adjusts the reward percentage (0-100%)
- Owner only

**`set-platform-fee`**
- Adjusts the platform fee percentage (0-100%)
- Owner only

## Read-Only Functions

- `get-station`: Retrieve station details
- `get-session`: Retrieve session details
- `get-user-balance`: Check user's available balance
- `get-reward-points`: Check user's reward points
- `get-station-rating`: Get average rating and count
- `get-station-count`: Total registered stations
- `get-session-count`: Total sessions created

## Economic Model

### Transaction Flow
1. User deposits STX into contract
2. User starts session at a station
3. User ends session with units consumed
4. Contract calculates: `total-cost = units × price-per-unit`
5. Platform fee (5%): deducted and retained
6. Station revenue (95%): transferred to station owner
7. Rewards (10% of total cost): credited to user as points

### Example Transaction
- Units consumed: 100
- Price per unit: 10 STX
- Total cost: 1,000 STX
- Platform fee (5%): 50 STX
- Station receives: 950 STX
- User earns: 100 reward points

## Error Codes

- `u100`: Owner privileges required
- `u101`: Record not found
- `u102`: Unauthorized access
- `u103`: Insufficient funds
- `u104`: Station currently active
- `u105`: Invalid input parameters
- `u106`: Session already active
- `u107`: Station is offline

## Security Considerations

- Only station owners can modify their stations
- Only session users can end their own sessions
- All fund transfers are validated before execution
- Balance checks prevent overdrafts
- Admin functions restricted to contract owner
- Rates and fees capped at 100% maximum

## Usage Example

```clarity
;; Register a station
(contract-call? .energy-station register-station 
  "123 Main St, Lagos" 
  u10 
  u1000)

;; Deposit funds
(contract-call? .energy-station deposit-funds u5000)

;; Start charging
(contract-call? .energy-station start-session u1)

;; End session after consuming 100 units
(contract-call? .energy-station end-session u1 u100)

;; Rate the station
(contract-call? .energy-station rate-station u1 u5)

;; Redeem rewards
(contract-call? .energy-station redeem-rewards u100)
```
