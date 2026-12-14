# NEXU

### One Platform. Connected Business. Smarter Management.

NEXU is an open-source Enterprise Resource Planning (ERP) and business management platform designed to bring essential business operations together in a unified, modern and scalable application.

Built with Flutter and Firebase, NEXU aims to simplify business management for entrepreneurs, startups, retailers, small and medium-sized enterprises, and growing organizations.

## Overview

Managing a business often requires multiple disconnected applications for inventory, sales, purchases, finance, accounting and workforce management.

NEXU aims to solve this challenge by providing an integrated digital workspace where businesses can manage their operations, monitor financial performance and maintain organized records through a consistent cross-platform experience.

## Key Features

### Business and Workspace Management

- Multiple business workspaces
- Organization management
- Team collaboration
- Role-based access control
- Workspace invitations
- Member and ownership management

### Customer and Supplier Management

- Customer and supplier directories
- Business contact management
- Outstanding balance tracking
- Customer receivables
- Supplier payables
- Transaction management

### Inventory and Stock Management

- Product and category management
- Stock tracking
- Warehouse management
- Stock transfers
- Inventory valuation
- Stock movement history
- Searchable inventory records

### Sales Management

- Sales recording
- Customer transactions
- Paid and credit sales
- Sales returns and refunds
- Payment collection
- Sales history and filtering
- Inventory and finance integration

### Purchase Management

- Purchase orders
- Supplier management
- Stock receiving
- Purchase returns
- Supplier payments and refunds
- Purchase transaction history

### Invoicing

- Invoice creation and management
- Invoice numbering
- PDF invoice generation
- Invoice drafts and issuance
- Credit notes
- Invoice-linked returns

### Finance and Accounting

- Financial account management
- Income and expense tracking
- Account transfers
- Custom transaction categories
- Double-entry journal entries
- General ledger functionality
- Trial balance
- Profit and loss reporting
- Balance sheet reporting
- Classified cash flow reporting

### Budget and Expense Management

- Monthly expense budgets
- Category-based budgets
- Budget utilization tracking
- Expense monitoring
- Financial summaries

### Workforce Management

- Employee profiles
- Attendance management
- Payroll records
- Workforce organization
- Role-based access to sensitive information

### Reports and Analytics

- Financial reports
- Outstanding balance reports
- Budget reports
- Accounting statements
- Date-based financial analysis
- CSV data export

### User Experience

- Modern and responsive interface
- Light and dark themes
- Adaptive mobile and desktop layouts
- Centralized business dashboard
- Customizable appearance
- Consistent navigation across modules

## Technology Stack

| Technology | Purpose |
|---|---|
| Flutter | Cross-platform application development |
| Dart | Application programming language |
| Firebase Authentication | Identity and authentication |
| Cloud Firestore | Cloud database |
| Cloud Functions | Backend services and business logic |
| TypeScript | Backend development |
| Java | Android native integration |
| Firebase Emulator Suite | Local development and testing |
| GitHub Actions | Continuous integration and verification |

## Platform Support

NEXU is developed using a cross-platform architecture.

| Platform | Status |
|---|---|
| Android | Development builds verified |
| Windows | Development builds verified |
| Web | Development builds verified |
| iOS | Planned verification |
| macOS | Planned verification |
| Linux | Planned verification |

Platform availability and functionality may vary during development.

## Architecture

NEXU follows a modular, feature-oriented architecture that separates presentation, domain logic, data access and backend services.

The application is designed around:

- Modular feature development
- Organization-scoped data management
- Reusable interface components
- Server-side business validation
- Secure authentication and authorization
- Transaction integrity
- Maintainable and testable application logic

## Security

Security is an important part of the NEXU development process.

The platform incorporates:

- Firebase Authentication
- Email verification
- Role-based authorization
- Workspace-level data isolation
- Firestore security rules
- Server-side validation
- Atomic financial and inventory operations
- Duplicate transaction prevention
- Transaction recovery mechanisms
- Restricted access to sensitive business information

The public repository uses a demonstration Firebase configuration for local development. Production credentials and private business records are not intended to be distributed with the source code.

NEXU remains under active development and should undergo an independent security review before production use.

## Getting Started

### Prerequisites

Ensure the following tools are installed:

- Flutter SDK
- Dart SDK
- Git
- Node.js and npm
- Firebase CLI
- Java Development Kit
- Android Studio or another compatible development environment

Additional platform-specific tools may be required.

### Clone the Repository

    git clone https://github.com/anandrajsharma21/NEXU.git
    cd NEXU

### Install Flutter Dependencies

    flutter pub get

### Install Backend Dependencies

    npm --prefix functions ci

### Build Cloud Functions

    npm --prefix functions run build

### Start Firebase Emulators

    firebase emulators:start --project demo-nexu --only auth,firestore,functions

### Run the Application

Open another terminal and execute:

    flutter run --dart-define=NEXU_FIREBASE_EMULATOR=true

To run on Windows:

    flutter run -d windows --dart-define=NEXU_FIREBASE_EMULATOR=true

To run on Chrome:

    flutter run -d chrome --dart-define=NEXU_FIREBASE_EMULATOR=true

For hosted Firebase usage, configure your own Firebase project and generate the appropriate platform configuration using FlutterFire CLI.

## Project Structure

| Directory | Description |
|---|---|
| lib/ | Flutter application source code |
| functions/ | Backend services and business logic |
| assets/ | Application resources |
| test/ | Flutter unit and widget tests |
| firestore-tests/ | Firestore security tests |
| android/ | Android platform configuration |
| windows/ | Windows platform configuration |
| web/ | Web platform configuration |
| ios/ | iOS platform configuration |
| macos/ | macOS platform configuration |
| linux/ | Linux platform configuration |
| docs/ | Project documentation |
| licenses/ | Third-party license information |

## Testing

NEXU includes automated tests covering application functionality, business logic, responsive layouts, backend operations and database security.

Run Flutter analysis:

    flutter analyze

Run Flutter tests:

    flutter test

Run backend linting:

    npm --prefix functions run lint

Build the backend:

    npm --prefix functions run build

For additional testing instructions, refer to the project documentation.

## Development Status

NEXU is currently under active development.

The project includes functional implementations of several core ERP modules. Additional features, integrations, security improvements and platform verification are being developed.

Some functionality remains experimental or incomplete.

NEXU should not currently be considered a fully certified accounting, taxation, payroll or production-ready ERP solution.

## Project Vision

The long-term vision of NEXU is to create an accessible, flexible and comprehensive business management ecosystem that helps organizations operate more efficiently.

Future development focuses on:

- Comprehensive accounting integration
- Advanced financial reporting
- Regional taxation support
- Expanded inventory management
- Advanced workforce management
- Improved data backup and recovery
- Enhanced customization
- Internationalization and localization
- Multi-currency capabilities
- Performance and scalability improvements
- Expanded cross-platform support

## Documentation

Additional project documentation is available in the [docs](docs/) directory.

- [Architecture](docs/ARCHITECTURE.md)
- [Setup Guide](docs/SETUP.md)
- [Firebase Configuration](docs/FIREBASE_SETUP.md)
- [Features](docs/FEATURES.md)
- [Testing](docs/TESTING.md)
- [Known Issues](docs/KNOWN_ISSUES.md)

## Contributing

Contributions from developers, designers, testers and open-source enthusiasts are welcome.

You can contribute by:

- Reporting bugs
- Suggesting improvements
- Improving documentation
- Developing new features
- Improving accessibility
- Writing automated tests
- Reviewing code
- Improving performance and security

Please review the [Contribution Guidelines](CONTRIBUTING.md) before submitting changes.

## Security Reporting

If you discover a potential security vulnerability, please report it responsibly through an available private reporting channel.

Avoid publishing sensitive vulnerability details, credentials or private business information in public GitHub issues.

## License

NEXU is licensed under the **GNU General Public License v3.0 (GPL-3.0)**.

See the [LICENSE](LICENSE) file for the complete license terms.

Third-party components and assets remain subject to their respective licenses.

## Project Maintainer

**Anand Raj Sharma**

GitHub: [anandrajsharma21](https://github.com/anandrajsharma21)

## Support the Project

If you find NEXU useful or believe in its vision, consider supporting its development by starring the repository, sharing feedback, reporting issues or contributing to the project.

---

### NEXU — Connecting Business Operations.

Built with a vision for accessible, modern and integrated business management.
