# Battle Royale Chain

A competitive battle royale tournament smart contract built on the Stacks blockchain with automated prize distribution.

## Overview

Battle Royale Chain enables players to compete in organized tournaments with transparent, automated prize distribution. Tournament creators can set entry fees, player limits, and manage game progression while the smart contract handles all payments and prize distributions trustlessly.

## Features

### 🎮 Tournament Management
- Create custom tournaments with configurable entry fees and player limits
- Automatic prize pool accumulation from entry fees
- Status tracking: `open` → `in-progress` → `finished`
- Minimum 3 players required to start

### 💰 Automated Prize Distribution
- **1st Place:** 50% of prize pool
- **2nd Place:** 30% of prize pool
- **3rd Place:** 20% of prize pool
- **Platform Fee:** 5% (adjustable by contract owner, max 20%)
- Instant payment upon tournament completion

### 📊 Player Statistics
- Total tournaments played
- Total tournaments won
- Lifetime earnings tracking
- Individual tournament placement history

### 🔒 Security Features
- Only tournament creators can start/finish their tournaments
- Duplicate registration prevention
- Player validation before prize distribution
- Entry fee payment verification
- Owner-only administrative functions

## Contract Architecture

### Data Structures

**Tournaments:**
```clarity
{
  creator: principal,
  entry-fee: uint,
  prize-pool: uint,
  max-players: uint,
  current-players: uint,
  status: string-ascii,
  winner: optional principal,
  second-place: optional principal,
  third-place: optional principal,
  created-at: uint
}
```

**Players:**
```clarity
{
  registered: bool,
  placement: uint,
  prize-claimed: bool
}
```

**Player Stats:**
```clarity
{
  tournaments-played: uint,
  tournaments-won: uint,
  total-earnings: uint
}
```

## Usage Guide

### For Tournament Creators

#### 1. Create a Tournament
```clarity
(contract-call? .battle-royale-chain create-tournament u1000000 u10)
```
- `entry-fee`: Amount in microSTX (1000000 = 1 STX)
- `max-players`: Maximum number of players (minimum 3)

#### 2. Start the Tournament
```clarity
(contract-call? .battle-royale-chain start-tournament u1)
```
- Only callable by tournament creator
- Requires at least 3 registered players
- Changes status from `open` to `in-progress`

#### 3. Finish the Tournament
```clarity
(contract-call? .battle-royale-chain finish-tournament 
  u1 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
  'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE
  'SP1HTBVD3JG9C05J7HBJTHGR0GGW7KXW28M5JS8QE)
```
- `tournament-id`: The tournament ID
- `winner`, `second`, `third`: Principal addresses of top 3 players
- Automatically distributes prizes to all winners
- Updates player statistics

### For Players

#### 1. Register for Tournament
```clarity
(contract-call? .battle-royale-chain register-for-tournament u1)
```
- Automatically transfers entry fee from your wallet
- Adds you to the tournament roster
- Increases the prize pool

#### 2. Check Tournament Info
```clarity
(contract-call? .battle-royale-chain get-tournament u1)
```

#### 3. Check Your Stats
```clarity
(contract-call? .battle-royale-chain get-player-stats tx-sender)
```

#### 4. Check Your Registration
```clarity
(contract-call? .battle-royale-chain get-player-registration u1 tx-sender)
```

### Read-Only Functions

```clarity
;; Get tournament details
(get-tournament tournament-id)

;; Get player registration status
(get-player-registration tournament-id player-address)

;; Get player statistics
(get-player-stats player-address)

;; Get total tournament count
(get-tournament-count)

;; Calculate prize distribution for a given pool
(calculate-prizes prize-pool-amount)
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Only contract owner can perform this action |
| u101 | err-not-found | Tournament or player not found |
| u102 | err-already-registered | Player already registered for tournament |
| u103 | err-tournament-full | Tournament has reached max players |
| u104 | err-tournament-started | Tournament already started |
| u105 | err-tournament-not-started | Tournament not in progress |
| u106 | err-insufficient-payment | Entry fee payment failed |
| u107 | err-already-finished | Tournament already finished |
| u108 | err-invalid-placement | Invalid player placement |
| u109 | - | Max players must be greater than 2 |
| u110 | - | Need at least 3 players to start |
| u111 | - | Platform fee cannot exceed 20% |

## Prize Calculation Example

**Tournament with 10 players, 1 STX entry fee:**

- **Total Prize Pool:** 10 STX
- **Platform Fee (5%):** 0.5 STX
- **Distributable Pool:** 9.5 STX
- **1st Place (50%):** 4.75 STX
- **2nd Place (30%):** 2.85 STX
- **3rd Place (20%):** 1.9 STX

## Deployment

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet with STX for deployment

### Steps

1. **Initialize Project**
```bash
clarinet new battle-royale-chain
cd battle-royale-chain
```

2. **Add Contract**
Copy the contract code to `contracts/battle-royale-chain.clar`

3. **Check Contract**
```bash
clarinet check
```

4. **Test Contract**
```bash
clarinet test
```

5. **Deploy to Testnet**
```bash
clarinet deploy --testnet
```

6. **Deploy to Mainnet**
```bash
clarinet deploy --mainnet
```

## Testing

Create test files in the `tests/` directory:

```typescript
import { Clarinet, Tx, Chain, Account, types } from 'https://deno.land/x/clarinet@v1.0.0/index.ts';
import { assertEquals } from 'https://deno.land/std@0.90.0/testing/asserts.ts';

Clarinet.test({
    name: "Can create and register for tournament",
    async fn(chain: Chain, accounts: Map<string, Account>) {
        const deployer = accounts.get('deployer')!;
        const player1 = accounts.get('wallet_1')!;
        
        let block = chain.mineBlock([
            Tx.contractCall('battle-royale-chain', 'create-tournament', 
                [types.uint(1000000), types.uint(10)], 
                deployer.address),
            Tx.contractCall('battle-royale-chain', 'register-for-tournament',
                [types.uint(1)],
                player1.address)
        ]);
        
        assertEquals(block.receipts.length, 2);
        block.receipts[0].result.expectOk().expectUint(1);
        block.receipts[1].result.expectOk().expectBool(true);
    },
});
```

## Admin Functions

### Update Platform Fee
```clarity
(contract-call? .battle-royale-chain update-platform-fee u10)
```
- Only callable by contract owner
- Maximum fee: 20%
- Affects future tournaments only

## Security Considerations

1. **Entry Fees:** All entry fees are held by the contract until tournament completion
2. **Prize Distribution:** Automatic and atomic - all prizes distributed in single transaction
3. **Access Control:** Tournament creators have exclusive control over their tournaments
4. **Validation:** All player addresses validated before prize distribution
5. **No Reentrancy:** Uses Clarity's built-in protection against reentrancy attacks

## Roadmap

- [ ] Multi-tournament participation
- [ ] Team-based tournaments
- [ ] Spectator mode and betting
- [ ] Tournament brackets/phases
- [ ] ELO rating system
- [ ] NFT trophies for winners
- [ ] Sponsored tournaments
- [ ] Recurring tournaments

## Contributing

Contributions are welcome! Please follow these steps:

1. Fork the repository
2. Create a feature branch
3. Write tests for new features
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request

