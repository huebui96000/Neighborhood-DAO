# 🏘️ Neighborhood DAO

A decentralized autonomous organization for local community governance, enabling neighbors to collectively make decisions about community maintenance, budgets, and events.

## 🌟 Features

- 👥 **Community Membership**: Join the DAO and become a voting member
- 💰 **Treasury Management**: Contribute STX to the community treasury
- 📝 **Proposal Creation**: Create proposals for community decisions
- 🗳️ **Voting System**: Vote on proposals with weighted voting power
- ⚡ **Proposal Execution**: Automatically execute passed proposals
- 🔒 **Emergency Controls**: Owner emergency functions for safety

## 🚀 Getting Started

### Prerequisites

- Clarinet installed
- Stacks wallet with STX tokens

### Installation

```bash
clarinet new neighborhood-dao
cd neighborhood-dao
```

Copy the contract code into `contracts/Neighborhood-DAO.clar`

## 📖 Usage

### Joining the DAO

```clarity
(contract-call? .Neighborhood-DAO join-dao)
```

### Contributing to Treasury

```clarity
(contract-call? .Neighborhood-DAO contribute-to-treasury u1000000)
```

### Creating a Proposal

```clarity
(contract-call? .Neighborhood-DAO create-proposal 
  "Community Garden" 
  "Fund a new community garden in the park" 
  u5000000 
  (some 'SP1234567890) 
  "payment")
```

### Voting on Proposals

```clarity
(contract-call? .Neighborhood-DAO vote-on-proposal u1 true)
```

### Executing Proposals

```clarity
(contract-call? .Neighborhood-DAO execute-proposal u1)
```

## 🔍 Read-Only Functions

- `is-member`: Check if an address is a DAO member
- `get-member-voting-power`: Get voting power of a member
- `get-proposal`: Retrieve proposal details
- `get-treasury-balance`: Check current treasury balance
- `get-proposal-status`: Get current status of a proposal
- `has-voted`: Check if member has voted on a proposal

## 🏗️ Contract Architecture

### Data Structures

- **Members**: Track DAO membership status
- **Voting Power**: Weight of each member's vote based on contributions
- **Proposals**: Community proposals with voting results
- **Votes**: Individual vote records to prevent double voting

### Proposal Types

- `payment`: Transfer STX from treasury to recipient
- `governance`: General governance decisions
- `maintenance`: Community maintenance proposals
- `event`: Community event planning

## ⚙️ Configuration

- **Voting Period**: Default 144 blocks (~24 hours)
- **Minimum Voting Power**: 1 (base membership)
- **Contribution Multiplier**: 1 voting power per 1 STX contributed

## 🛡️ Security Features

- Member-only proposal creation and voting
- Anti-double voting protection
- Time-locked voting periods
- Treasury balance validation
- Emergency withdrawal for contract owner

## 🧪 Testing

```bash
clarinet test
```

## 📄 License

MIT License - Build amazing communities! 🌟
```

**Git Commit Message:**
```
feat: implement Neighborhood DAO smart contract for local community governance
```

**GitHub Pull Request Title:**
```
🏘️ Add Neighborhood DAO Smart Contract for Community Governance
```

**GitHub Pull Request Description:**
```
## Summary
Added a complete Neighborhood DAO smart contract that enables local communities to make collective decisions about maintenance, budgets, and events through decentralized governance.

## Features Added
- ✅ Community membership system with voting power
- ✅ Treasury management with STX contributions
- ✅ Proposal creation and voting mechanism
- ✅ Automatic proposal execution
- ✅ Weighted voting based on community contributions
- ✅ Emergency controls and security measures

## Contract Functions
- Member management (join, voting power tracking)
- Treasury operations (contribute, withdraw)
- Governance (create proposals, vote, execute)
- Read-only queries for all contract state

## Files Changed
- `contracts/Neighborhood-DAO.clar` - Main smart contract implementation
- `README.md` - Complete documentation and usage guide

Ready for community testing and deployment! 🚀
