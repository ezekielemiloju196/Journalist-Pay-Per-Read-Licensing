# 📰 Journalist Pay-Per-Read Licensing

> A decentralized micropayment system that enables readers to pay journalists and sources directly for quality content

## 🚀 Overview

This smart contract creates a fair, transparent marketplace where:
- 📝 Journalists publish articles with custom pricing
- 👥 Readers pay micro-fees for 24-hour access
- 💰 Revenue is automatically shared between journalists and sources
- 🔒 Access is time-limited and secure

## ✨ Features

- **📄 Article Publishing**: Journalists can publish articles with custom pricing
- **💳 Micropayments**: Readers pay small fees for temporary access
- **🤝 Revenue Sharing**: Automatic 70/30 split between journalists and sources
- **⏰ Time-Limited Access**: 24-hour access windows for purchased content
- **💸 Earnings Withdrawal**: Separate withdrawal systems for journalists and sources
- **🛡️ Platform Fees**: Configurable platform fee (default 5%)

## 🔧 Usage

### For Journalists

#### Publish an Article
```clarity
(contract-call? .journalist-pay-per-read-licensing publish-article u1000000 (some 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7))
```
- `price`: Price in microSTX (1000000 = 1 STX)
- `source`: Optional source principal for revenue sharing

#### Withdraw Earnings
```clarity
(contract-call? .journalist-pay-per-read-licensing withdraw-journalist-earnings)
```

#### Deactivate an Article
```clarity
(contract-call? .journalist-pay-per-read-licensing deactivate-article u1)
```

### For Readers

#### Purchase Article Access
```clarity
(contract-call? .journalist-pay-per-read-licensing purchase-access u1)
```

#### Check Access Status
```clarity
(contract-call? .journalist-pay-per-read-licensing has-access tx-sender u1)
```

### For Sources

#### Withdraw Earnings
```clarity
(contract-call? .journalist-pay-per-read-licensing withdraw-source-earnings)
```

## 📊 Read-Only Functions

### Get Article Details
```clarity
(contract-call? .journalist-pay-per-read-licensing get-article u1)
```

### Check Earnings
```clarity
(contract-call? .journalist-pay-per-read-licensing get-journalist-earnings 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
(contract-call? .journalist-pay-per-read-licensing get-source-earnings 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

## 💡 Economic Model

- **Platform Fee**: 5% (configurable by contract owner)
- **Revenue Split**: 
  - With source: 70% journalist, 30% source
  - Without source: 100% journalist
- **Access Duration**: 24 hours (144 blocks)

## 🛠️ Development

### Prerequisites
- Clarinet CLI
- Stacks wallet for testing

### Setup
```bash
git clone https://github.com/yourusername/journalist-pay-per-read-licensing
cd journalist-pay-per-read-licensing
clarinet check
```

### Testing
```bash
clarinet test
```

### Deploy
```bash
clarinet deploy --testnet
```

## 🔐 Security Features

- **Access Control**: Only article owners can deactivate their content
- **Time-Based Access**: Automatic expiration prevents permanent access
- **Secure Transfers**: All STX transfers use built-in security
- **Overflow Protection**: Safe arithmetic operations throughout

## 🌟 Benefits

### For Journalists
- 💰 Direct monetization of content
- 🎯 Custom pricing per article
- 📈 Transparent earnings tracking
- 🤝 Easy collaboration with sources

### For Readers
- 💳 Pay only for what you read
- ⚡ Instant access after payment
- 🔒 Secure, time-limited access
- 💸 No recurring subscriptions

### For Sources
- 🏆 Get rewarded for providing information
- 💰 Automatic revenue sharing
- 📊 Track earnings transparently
- 🤝 Incentivize quality sourcing

## 📝 License

MIT License - see LICENSE file for details

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch
3. Commit your changes
4. Push to the branch
5. Open a Pull Request

---

Built with ❤️ on Stacks blockchain
