# 🔬 Open Research Funding Pool

A decentralized autonomous organization (DAO) for democratizing research funding through blockchain technology. This smart contract enables researchers to submit proposals, allows token holders to vote, and releases funds based on milestone completion.

## 🎯 Problem & Solution

**Problem**: Traditional research funding is slow, opaque, and bureaucratic, creating barriers for innovative research.

**Solution**: A transparent, milestone-based funding system where:
- 🗳️ Token holders democratically vote on proposals
- 💰 Funds are released in tranches based on milestone completion
- ✅ Oracle verification ensures accountability
- ⚡ Smart contracts automate the entire process

## 🚀 Key Features

- **📝 Proposal Submission**: Researchers can submit detailed funding proposals
- **🗳️ Democratic Voting**: Token-weighted voting system for fair decision making
- **🎯 Milestone-Based Release**: Funds released incrementally upon milestone completion
- **🔍 Oracle Verification**: Independent verification of milestone completion
- **💎 Token Economy**: Mint tokens to participate in governance
- **🏦 Pool Management**: Community-managed funding pool

## 🛠️ Usage Instructions

### For Researchers

1. **Mint Governance Tokens** (minimum 100 for proposal deposit):
   ```clarity
   (contract-call? .Open-Research-Funding-Pool mint-tokens u1000)
   ```

2. **Submit Research Proposal**:
   ```clarity
   (contract-call? .Open-Research-Funding-Pool submit-proposal 
     "AI Cancer Detection" 
     "Developing ML models for early cancer detection using medical imaging"
     u50000 
     u3)
   ```

3. **Add Milestones** (after proposal submission):
   ```clarity
   (contract-call? .Open-Research-Funding-Pool add-milestone 
     u1 
     u1 
     "Complete data collection and preprocessing" 
     u15000)
   ```

4. **Complete Milestones**:
   ```clarity
   (contract-call? .Open-Research-Funding-Pool complete-milestone u1 u1)
   ```

### For Token Holders

1. **Mint Tokens** to participate in governance:
   ```clarity
   (contract-call? .Open-Research-Funding-Pool mint-tokens u500)
   ```

2. **Vote on Proposals** (true = yes, false = no):
   ```clarity
   (contract-call? .Open-Research-Funding-Pool vote-on-proposal u1 true)
   ```

3. **Finalize Voting** (after voting period ends):
   ```clarity
   (contract-call? .Open-Research-Funding-Pool finalize-voting u1)
   ```

### For the Community

1. **Contribute to Funding Pool**:
   ```clarity
   (contract-call? .Open-Research-Funding-Pool deposit-to-pool u10000)
   ```

2. **Oracle Verification** (contract owner only):
   ```clarity
   (contract-call? .Open-Research-Funding-Pool verify-milestone u1 u1)
   ```

3. **Release Milestone Funds** (after verification):
   ```clarity
   (contract-call? .Open-Research-Funding-Pool release-milestone-funds u1 u1)
   ```

## 📊 Contract Constants

- **Voting Period**: 144 blocks (~24 hours)
- **Minimum Vote Threshold**: 1,000 tokens
- **Proposal Deposit**: 100 tokens
- **Maximum Milestones**: 10 per proposal

## 🔍 Read-Only Functions

- `get-proposal`: View proposal details
- `get-milestone`: View milestone information
- `get-user-vote`: Check voting history
- `get-user-tokens`: View token balance
- `get-total-pool-funds`: Check pool balance
- `get-next-proposal-id`: Get next proposal ID

## 📈 Proposal Lifecycle

1. **📝 Submission**: Researcher submits proposal with deposit
2. **🗳️ Voting**: 144-block voting period for token holders
3. **✅ Approval**: Proposals need majority + minimum threshold
4. **🎯 Milestones**: Researcher completes milestones sequentially
5. **🔍 Verification**: Oracle validates milestone completion
6. **💰 Release**: Funds released automatically upon verification

## 🏗️ Development Setup

1. **Install Clarinet**:
   ```bash
   curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
   cargo install clarinet-cli
   ```

2. **Check Contract**:
   ```bash
   clarinet check
   ```

3. **Run Tests**:
   ```bash
   npm install
   npm test
   ```

## 🔐 Security Features

- **Access Control**: Role-based permissions for different functions
- **Input Validation**: Comprehensive parameter checking
- **Deposit System**: Prevents spam proposals
- **Sequential Milestones**: Ensures proper project progression
- **Oracle Verification**: Independent milestone validation

## 🤝 Contributing

Contributions are welcome! Please ensure all changes pass `clarinet check` before submitting.

---

*Built with ❤️ for the research community using Stacks blockchain*
