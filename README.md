# BookPass - Blockchain Library Cards 📚

A decentralized library system that manages digital library cards and book borrowing rights on the blockchain.

## Overview

BookPass is an innovative blockchain-based library management system that digitizes traditional library cards and book borrowing processes. By leveraging smart contracts on the Stacks blockchain, BookPass creates a transparent, secure, and efficient system for managing library memberships and book lending.

## Core Features

### 🎫 Digital Library Cards
- **Blockchain-based Membership**: Library cards are issued as digital assets on-chain
- **Membership Tiers**: Different membership levels with varying borrowing privileges  
- **Automatic Expiry**: Time-based membership management with renewal capabilities
- **Transfer Rights**: Members can transfer unused borrowing rights to others

### 📖 Book Registry & Management  
- **Digital Book Catalog**: Comprehensive on-chain book registry with metadata
- **Availability Tracking**: Real-time book availability and reservation system
- **Borrowing History**: Complete audit trail of all borrowing activities
- **Late Fee Management**: Automated late fee calculation and enforcement

### 🔐 Security & Transparency
- **Immutable Records**: All transactions recorded permanently on blockchain
- **Access Control**: Role-based permissions for librarians and members
- **Anti-fraud Protection**: Cryptographic security prevents unauthorized access
- **Transparent Operations**: Public visibility into library operations and statistics

## Smart Contracts

### Library Cards Contract (`library-cards.clar`)
The core membership management contract that handles:
- Library card issuance and renewal
- Membership tier management  
- Borrowing limit tracking
- Member authentication and authorization

### Book Registry Contract (`book-registry.clar`)
The book management contract responsible for:
- Book catalog maintenance
- Borrowing and return processing
- Availability status updates
- Late fee calculations and collection

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) - Stacks smart contract development tool
- Node.js and npm for testing
- Git for version control

### Installation

1. Clone the repository:
   ```bash
   git clone <repository-url>
   cd BookPass
   ```

2. Install dependencies:
   ```bash
   npm install
   ```

3. Check contract syntax:
   ```bash
   clarinet check
   ```

4. Run tests:
   ```bash
   npm test
   ```

### Development

The project follows standard Clarinet development practices:

- `contracts/` - Smart contract source code (.clar files)
- `tests/` - Contract tests and scenarios
- `settings/` - Network configuration files
- `Clarinet.toml` - Project configuration

### Testing

Run the test suite to ensure all contracts function correctly:

```bash
clarinet test
```

## Usage Examples

### Library Card Management

```clarity
;; Issue a new library card
(contract-call? .library-cards issue-card u1 "Standard")

;; Check card status
(contract-call? .library-cards get-card-info tx-sender)

;; Renew membership
(contract-call? .library-cards renew-card u30) ;; 30 days
```

### Book Operations

```clarity
;; Add a new book to registry
(contract-call? .book-registry add-book 
  "The Stacks Blockchain Guide" 
  "Blockchain Press" 
  u2023)

;; Borrow a book
(contract-call? .book-registry borrow-book u1 u14) ;; 14 days

;; Return a book
(contract-call? .book-registry return-book u1)
```

## Project Structure

```
BookPass/
├── contracts/
│   ├── library-cards.clar
│   └── book-registry.clar
├── tests/
│   ├── library-cards_test.ts
│   └── book-registry_test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Key Benefits

### For Libraries
- **Reduced Operational Costs**: Automated processes reduce manual administrative work
- **Enhanced Security**: Blockchain technology prevents card duplication and fraud
- **Better Analytics**: Comprehensive data on borrowing patterns and member behavior
- **Interoperability**: Potential for cross-library system integration

### For Library Members  
- **Digital Convenience**: No physical cards to carry or lose
- **Transparent Fees**: Clear visibility into charges and due dates
- **Borrowing History**: Complete record of all borrowed materials
- **Flexible Access**: Access library services from anywhere

### For Developers
- **Open Source**: Full transparency and community contributions welcome
- **Extensible Design**: Easy to add new features and integrations
- **Well-tested**: Comprehensive test suite ensures reliability
- **Documentation**: Clear code and comprehensive guides

## Roadmap

- **Phase 1**: Core library card and book management (Current)
- **Phase 2**: Multi-library network support
- **Phase 3**: NFT integration for special collections  
- **Phase 4**: Mobile app development
- **Phase 5**: Integration with existing library systems

## Contributing

We welcome contributions to BookPass! Please follow these steps:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Contact

For questions, suggestions, or collaboration opportunities, please open an issue or reach out to the development team.

---

**Revolutionizing library services through blockchain technology** 🚀
