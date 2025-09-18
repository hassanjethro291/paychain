# Paychain - On-Chain Payroll System

## Overview

Paychain is a decentralized payroll management system built on the Stacks blockchain using Clarity smart contracts. It enables employers to manage payroll operations transparently and securely through blockchain technology, allowing for automated salary payments, payroll scheduling, and comprehensive employee management.

## Features

### Core Functionality
- **Employee Management**: Register and manage employee profiles with wallet addresses
- **Salary Configuration**: Set up salary amounts and payment frequencies for each employee
- **Automated Payroll**: Execute payroll runs with automatic STX token distribution
- **Payment History**: Track all payroll transactions and payment records
- **Access Control**: Role-based permissions for employers and administrators
- **Transparent Operations**: All payroll activities recorded immutably on-chain

### Smart Contract Components
1. **Employee Registry**: Manages employee onboarding and profile information
2. **Payroll Manager**: Handles salary calculations and payment distributions
3. **Payment Tracking**: Records payment history and status monitoring
4. **Security Controls**: Implements authorization and fund management safeguards

## How It Works

1. **Company Setup**: Employers initialize their payroll system with company details
2. **Employee Onboarding**: Add employees with their wallet addresses and salary information
3. **Payroll Funding**: Employers deposit STX tokens into the payroll contract
4. **Payment Processing**: Execute payroll runs to distribute salaries to all employees
5. **History Tracking**: Monitor payment history and employee records
6. **Balance Management**: Track payroll fund balances and funding requirements

## Technical Architecture

- **Blockchain**: Stacks (STX)
- **Language**: Clarity
- **Contract Files**: 
  - `employee-registry.clar` - Manages employee profiles and registration
  - `payroll-manager.clar` - Handles payroll execution and fund distribution

## Smart Contract Security

- Funds are secured in contract escrow with multi-signature controls
- Role-based access control for payroll operations
- Transparent salary and payment tracking on-chain
- Automated payment distribution with fail-safes
- Immutable employment and payment records

## Use Cases

- **Small to Medium Businesses**: Streamlined payroll management for growing companies
- **Remote Teams**: Global payment distribution without banking restrictions
- **Freelancer Platforms**: Automated contractor payment systems
- **DAO Organizations**: Decentralized payroll for community contributors
- **Startup Operations**: Cost-effective payroll management for early-stage companies

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Stacks wallet for testing
- STX tokens for payroll funding

### Installation
```bash
git clone <repository-url>
cd paychain
npm install
```

### Testing
```bash
clarinet check
npm test
```

### Deployment
Follow Stacks documentation for mainnet deployment

## Key Benefits

✅ **Transparency**: All payroll operations are publicly verifiable on-chain  
✅ **Cost Efficiency**: Reduced payroll processing fees compared to traditional systems  
✅ **Global Reach**: Pay employees anywhere in the world without banking restrictions  
✅ **Automation**: Scheduled payroll runs reduce manual administrative work  
✅ **Security**: Blockchain-based security with immutable payment records  
✅ **Compliance**: Built-in audit trail for regulatory compliance  

## Contract Interaction Flow

1. **Initialize Payroll** → Company sets up payroll system
2. **Add Employees** → Register employee profiles with salary details
3. **Fund Payroll** → Deposit STX tokens for salary payments
4. **Execute Payroll** → Run payroll to distribute salaries
5. **Monitor Payments** → Track payment status and history
6. **Manage Employees** → Update salary information and employee status

## Future Enhancements

- Multi-token salary support (BTC, other SIP-10 tokens)
- Advanced payroll scheduling with time-based automation
- Employee self-service portals for payment history
- Integration with accounting and HR systems
- Tax calculation and reporting features

## Contributing

This project welcomes contributions from the community. Please ensure all contracts pass `clarinet check` before submitting.

## License

This project is open-source and available under standard open-source licensing.

---

**Paychain** - Revolutionizing payroll through blockchain transparency and automation.
