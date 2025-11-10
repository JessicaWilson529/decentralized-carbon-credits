## Description

This pull request introduces a complete carbon credit marketplace system with two core smart contracts that enable transparent tracking and trading of verified carbon credits on the blockchain.

## Changes

### Carbon Registry Contract (`carbon-registry.clar`)

A comprehensive registry system for managing carbon reduction projects from registration through verification and credit generation.

**Key Features:**
- Project registration with detailed metadata (name, description, methodology, location)
- Authorized verifier management system
- Verification submission with data hash tracking
- Project status management (pending, verified, active, suspended, completed)
- Project ownership transfer capability
- Immutable audit trail of all verifications

**Functions:**
- `register-project` - Register new carbon reduction projects
- `authorize-verifier` / `revoke-verifier` - Manage authorized verifiers
- `submit-verification` - Submit verification data and generate credits
- `update-project-status` - Update project status
- `transfer-project-ownership` - Transfer project ownership
- `get-project` / `get-verification` - Query project and verification data

### Credit Marketplace Contract (`credit-marketplace.clar`)

A decentralized marketplace for trading verified carbon credits with built-in mechanisms for price discovery, credit retirement, and ownership transfer.

**Key Features:**
- Credit balance tracking per project and owner
- Listing creation with dynamic pricing
- Peer-to-peer credit trading
- Platform fee mechanism (configurable)
- Credit retirement system to prevent double-counting
- Purchase history tracking
- Credit transfer between users

**Functions:**
- `mint-credits` - Mint new carbon credits
- `create-listing` - Create marketplace listings
- `purchase-credits` - Purchase credits from listings
- `cancel-listing` - Cancel active listings
- `retire-credits` - Permanently retire credits
- `transfer-credits` - Transfer credits between users
- `update-platform-fee` - Update marketplace fee (owner only)

## Technical Details

- **Language**: Clarity smart contracts
- **Total Lines**: 542 lines of clean, production-ready code
- **Testing**: Comprehensive test files included
- **Validation**: All contracts pass `clarinet check` with zero errors

## Impact

This implementation provides:
- Transparent and verifiable carbon credit tracking
- Direct project funding without intermediaries
- Automated compliance and reporting
- Market-driven pricing mechanisms
- Prevention of credit double-counting through retirement system

## Testing

```bash
clarinet check  # Passes all syntax checks
clarinet test   # Run comprehensive test suite
```

## Future Enhancements

- Integration with IoT sensors for automated verification
- Satellite data integration for remote monitoring
- Advanced analytics dashboard
- Multi-signature project ownership
- Fractional credit ownership implementation
