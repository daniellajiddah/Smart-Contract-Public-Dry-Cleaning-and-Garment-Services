# Smart Contract Public Dry Cleaning and Garment Services

A comprehensive blockchain-based system for managing dry cleaning operations, regulatory compliance, and consumer protection.

## System Overview

This system consists of five interconnected smart contracts that manage different aspects of dry cleaning operations:

### 1. Facility Licensing Contract (`facility-licensing.clar`)
- Issues and manages permits for chemical cleaning operations
- Tracks environmental compliance status
- Handles license renewals and revocations
- Maintains facility registration database

### 2. Chemical Tracking Contract (`chemical-tracking.clar`)
- Monitors use and disposal of perchloroethylene and other cleaning solvents
- Tracks chemical inventory and usage patterns
- Manages hazardous waste disposal records
- Ensures regulatory compliance for chemical handling

### 3. Garment Storage Contract (`garment-storage.clar`)
- Regulates unclaimed clothing storage procedures
- Manages disposal timelines and processes
- Tracks garment custody and ownership
- Handles storage fee calculations

### 4. Fire Safety Contract (`fire-safety.clar`)
- Ensures facilities meet fire prevention requirements
- Manages fire suppression system compliance
- Tracks safety inspections and certifications
- Handles emergency response protocols

### 5. Consumer Protection Contract (`consumer-protection.clar`)
- Manages liability for damaged or lost clothing items
- Handles dispute resolution processes
- Tracks customer complaints and resolutions
- Manages insurance and compensation claims

## Key Features

- **Regulatory Compliance**: Automated tracking of all regulatory requirements
- **Transparency**: Public visibility into facility compliance status
- **Consumer Protection**: Built-in mechanisms for dispute resolution
- **Environmental Safety**: Comprehensive chemical tracking and disposal monitoring
- **Fire Safety**: Automated compliance monitoring for fire prevention

## Contract Architecture

Each contract operates independently while maintaining data integrity across the system. The contracts use standardized error codes and data structures for consistency.

### Error Codes
- `u100`: Invalid input parameters
- `u101`: Unauthorized access
- `u102`: Resource not found
- `u103`: Operation not permitted
- `u104`: Insufficient balance
- `u105`: Expired license or permit

### Data Types
- Facilities are identified by unique facility IDs
- Chemical tracking uses batch numbers and timestamps
- Garments are tracked with unique claim tickets
- Safety records use inspection IDs
- Consumer claims use case numbers

## Deployment

1. Deploy contracts in the following order:
    - facility-licensing.clar
    - chemical-tracking.clar
    - garment-storage.clar
    - fire-safety.clar
    - consumer-protection.clar

2. Initialize each contract with appropriate admin principals

3. Configure regulatory parameters and compliance thresholds

## Testing

Run the test suite using:
\`\`\`
npm test
\`\`\`

Tests cover all contract functions, error conditions, and edge cases.

## License

This project is licensed under the MIT License.
