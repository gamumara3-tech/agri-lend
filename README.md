AgriLend is a decentralized agricultural loan marketplace built on the Stacks blockchain using Clarity smart contracts. The platform enables transparent tokenization of farm loans with clear repayment terms and tracking.

## Overview

AgriLend connects farmers who need financing with lenders willing to provide capital for agricultural projects. The platform tokenizes loans, making them tradeable while maintaining transparency in repayment schedules and loan performance.

## Features

### Core Functionality
- **Loan Creation**: Farmers can create loan requests with specific terms
- **Loan Funding**: Lenders can fund loans partially or fully
- **Tokenization**: Each loan is represented as a tokenized asset
- **Repayment Tracking**: Transparent tracking of loan repayments
- **Interest Calculation**: Automatic interest calculation and distribution
- **Loan Status Management**: Real-time loan status updates

### Key Components
1. **Loan Requests**: Farmers submit loan applications with collateral details
2. **Funding Mechanism**: Multi-lender support for larger loans
3. **Repayment System**: Scheduled repayments with penalty handling
4. **Token Management**: ERC-20 like tokens representing loan shares
5. **Emergency Functions**: Admin controls for exceptional circumstances

## Smart Contract Architecture

### Main Contract: `agri-lend-core`
- Manages loan lifecycle from creation to completion
- Handles token minting and transfers
- Processes repayments and interest distribution
- Maintains borrower and lender registries

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Stacks wallet for testing

### Installation
```bash
git clone <repository-url>
cd agri-lend
npm install
```

### Development
```bash
# Check contract syntax
clarinet check

# Run tests
clarinet test

# Deploy to devnet
clarinet deploy --devnet
```

## Usage

### For Farmers (Borrowers)
1. Register as a borrower
2. Create loan request with collateral information
3. Wait for funding from lenders
4. Make scheduled repayments
5. Receive collateral back upon completion

### For Lenders
1. Browse available loan requests
2. Fund loans (partial or full funding supported)
3. Receive loan tokens representing ownership
4. Collect interest payments
5. Transfer tokens if desired

## Contract Functions

### Public Functions
- `create-loan-request`: Create new loan application
- `fund-loan`: Provide funding for existing loan
- `make-repayment`: Make scheduled loan payment
- `transfer-loan-tokens`: Transfer loan ownership tokens

### Read-Only Functions
- `get-loan-details`: Retrieve loan information
- `get-borrower-info`: Get borrower details
- `get-lender-portfolio`: View lender's loan portfolio
- `calculate-interest`: Calculate current interest owed

## Security Features
- Multi-signature admin controls
- Collateral verification requirements
- Interest rate validation
- Emergency pause functionality
- Time-based access controls

## Testing
The project includes comprehensive tests covering:
- Loan creation and funding flows
- Repayment processing
- Token transfers
- Edge cases and error conditions

## License
MIT License

## Contributing
Please read our contributing guidelines before submitting pull requests.

## Support
For questions and support, please open an issue in the GitHub repository.