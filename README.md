A decentralized platform for tokenizing and trading film streaming revenue rights on the Stacks blockchain.

## Overview

CineFi Royalties Exchange enables filmmakers, producers, and rights holders to tokenize their streaming revenue rights into tradeable digital assets. Rights holders can fractionally sell their future streaming revenues, while investors can purchase and trade these revenue-sharing tokens on a transparent, blockchain-based marketplace.

## Core Features

### Film Registration & Tokenization
- Register films with metadata (title, genre, release date)
- Mint revenue-share tokens representing fractional ownership of streaming rights
- Set total token supply and revenue distribution parameters
- Track film status (active, paused, completed)

### Token Trading Marketplace
- List revenue tokens for sale at specified prices
- Buy tokens from other holders through peer-to-peer transactions
- Cancel listings and update prices dynamically
- Transparent price discovery and liquidity

### Revenue Distribution
- Deposit streaming revenue for registered films
- Automatic proportional distribution to all token holders
- Claim accumulated revenue based on token holdings
- Immutable revenue tracking and transparency

### Portfolio Management
- Track token holdings across multiple films
- View available claimable revenue per film
- Monitor total revenue claimed historically
- Query film performance and token circulation

## Smart Contract Architecture

The system consists of a single comprehensive smart contract (`cinefi-exchange`) that handles:
- Film registry and metadata storage
- Token minting and balance management
- Marketplace order book functionality
- Revenue collection and distribution logic
- Administrative controls for film registration

## Use Cases

1. **Independent Filmmakers**: Convert future streaming revenues into immediate capital
2. **Investors**: Gain exposure to film revenue streams with fractional ownership
3. **Rights Holders**: Maintain partial ownership while raising funding
4. **Secondary Market**: Trade revenue rights as liquid financial instruments

## Technical Details

- Built with Clarity smart contract language
- Deployed on Stacks blockchain
- Secure token accounting with SIP-010 principles
- Non-custodial revenue distribution
- Transparent on-chain order book

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for deployment

### Installation

```bash
clarinet check
clarinet test
```

### Deployment

Deploy to devnet for testing:
```bash
clarinet integrate
```

## Security Considerations

- Only registered film owners can mint tokens
- Revenue distributions are proportional and immutable
- No external contract dependencies
- Owner controls limited to film registration and pausing

## License

MIT License - See LICENSE file for details
