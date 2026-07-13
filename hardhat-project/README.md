# Sample Hardhat 3 Project (`node:test` and `viem`)

This project showcases a Hardhat 3 project using the native Node.js test runner (`node:test`) and the `viem` library for Ethereum interactions.

To learn more about Hardhat 3, please visit the [Getting Started guide](https://hardhat.org/docs/getting-started#getting-started-with-hardhat-3). To share your feedback, join our [Hardhat 3](https://hardhat.org/hardhat3-telegram-group) Telegram group or [open an issue](https://github.com/NomicFoundation/hardhat/issues/new) in our GitHub issue tracker.

## Project Overview

This is a RWA/Trade Finance Protocol with the following core contracts:

- **VerificationRegistry** - On-chain directory for organization verification (uses Identity IDs)
- **Identity** - Identity management for participants
- **Reputation** - Credit history and reputation tracking (uses Identity IDs)
- **TemplateRegistry** - Template and deal management
- **FeeController** - Platform fee configuration
- **ArbitrationTemplate** - Dispute resolution template
- **AgreementTemplate** - Agreement creation template
- **EscrowSplitTemplate** - Escrow with payment splitting
- **InvoiceTemplate** - Invoice creation template
- **SubscriptionTemplate** - Subscription management
- **RevenueShareTemplate** - Revenue distribution template

## Architecture

### Identity-Based Addressing

The protocol has been updated to use **Identity IDs** (uint256) instead of raw addresses for tracking reputation and verification. This provides:

- **Better abstraction**: Identity contracts can be upgraded without losing reputation history
- **Multi-address support**: Users can have multiple wallet addresses linked to the same identity
- **Privacy**: Off-chain identity can be verified without exposing personal information

#### Key Changes:
- `IReputation` functions now take `uint256 identityId` instead of `address party`
- `IVerification` functions now take `uint256 identityId` instead of `address org`
- Templates resolve addresses to identity IDs via the `IIdentity` contract

## Usage

### Running Tests

To run all the tests in the project, execute the following command:

```shell
npx hardhat test
```

You can also selectively run the Solidity or `node:test` tests:

```shell
npx hardhat test solidity
npx hardhat test nodejs
```

### Compiling Contracts

```shell
npx hardhat compile
```

## Deployment

### Prerequisites

1. Set environment variables:
   ```bash
   export DEPLOYER_PRIVATE_KEY="your_private_key_here"
   export USDC_ADDRESS="0x...USDC_on_arc_testnet"  # Optional, has default
   export TREASURY_ADDRESS="0x...treasury_address" # Optional, defaults to deployer
   ```

2. Ensure you have funds on the target network

### Deploy to ARC Testnet

```bash
npx hardhat run scripts/deploy-full-protocol.ts --network arcTestnet
```

This will deploy all protocol contracts and save deployment addresses to `deployments-arcTestnet.json`.

### Contract Addresses (ARC Testnet)

> **Latest Deployment**: All contracts verified on [ArcScan](https://testnet.arcscan.app)

| Contract | Address | Verified |
|----------|---------|----------|
| Identity | [`0x754DD9f8...`](https://testnet.arcscan.app/address/0x754DD9f8A8Eef03744738072Cfbb985Db769C7f9#code) | ✅ |
| VerificationRegistry | [`0xbcC26e56...`](https://testnet.arcscan.app/address/0xbcC26e56724C96e5c8DFf90647360F9E9a9c0a65#code) | ✅ |
| FeeController | [`0xe3657E92...`](https://testnet.arcscan.app/address/0xe3657E92748f0dABA81AE2bA83a520C8ABC575DE#code) | ✅ |
| ArbitrationTemplate | [`0x9ebBf528...`](https://testnet.arcscan.app/address/0x9ebBf528A650e35ebC8C2514DA4C6b891147b4A9#code) | ✅ |
| TemplateRegistry | [`0x4C5dA3bE...`](https://testnet.arcscan.app/address/0x4C5dA3bE7d5967Aed77E4047AE8b1a93a2a0b38B#code) | ✅ |
| Reputation | [`0x7Ed0dd65...`](https://testnet.arcscan.app/address/0x7Ed0dd653C8Adf33438255bFFDbc2D43ED5d8119#code) | ✅ |
| AgreementTemplate | [`0xbc94656c...`](https://testnet.arcscan.app/address/0xbc94656cAf51fBE30f203Ba92Ab884e6e7c67acD#code) | ✅ |
| EscrowSplitTemplate | [`0x83828c9c...`](https://testnet.arcscan.app/address/0x83828c9c89BC967D2117f064E4156E3EC171664B#code) | ✅ |
| InvoiceTemplate | [`0x809EF30b...`](https://testnet.arcscan.app/address/0x809EF30bee37E3e2eB34494b71671d0464904631#code) | ✅ |
| SubscriptionTemplate | [`0x1E7c4866...`](https://testnet.arcscan.app/address/0x1E7c4866dB2502d220590356f17D2f3Da227e637#code) | ✅ |
| RevenueShareTemplate | [`0xd2178628...`](https://testnet.arcscan.app/address/0xd21786287c207EAb65331860DAFed2F9F933bFEA#code) | ✅ |

**Network**: ARC Testnet (Chain ID: 5042002)  
**Explorer**: [testnet.arcscan.app](https://testnet.arcscan.app)  
**Deployer**: `0x9db14a46007d806532F5e12d4496F44df6a4e0Dc`  
**Deployment Date**: 2026-07-13

### Deploy to Polygon Amoy

```bash
npx hardhat run scripts/deploy-full-protocol.ts --network polygonAmoy
```

### Post-Deployment Setup

Run the setup script to register identities and configure the protocol:

```bash
npx hardhat run scripts/post-deployment-setup.ts --network arcTestnet
```

This will:
1. Register identities for sample addresses
2. Set up verification attestations for registered identities
3. Configure the platform fee (25 bps by default)

#### Manual Setup

1. **Register identities**:
   ```typescript
   // Admin/Registry registration (KYC workflow)
   await identity.registerIdentity(ownerAddress, companyHash);
   
   // Self-registration (open)
   await identity.selfRegister(companyHash);
   ```

2. **Set verification attestations**:
   ```typescript
   const attestation = {
     claim: keccak256("kyc_verified"),
     issuer: verifierAddress,
     issuedAt: block.timestamp,
     expiresAt: expiryTimestamp,
     revoked: false
   };
   await verificationRegistry.setAttestation(identityId, attestation);
   ```

3. **Set platform fee**:
   ```typescript
   await feeController.setFeeBps(25); // 0.25%
   ```

4. **Authorize arbitrators**:
   ```typescript
   await arbitrationTemplate.authorizeArbitrator(arb_address);
   ```

#### Deployed Protocol State

| Identity ID | Owner | Verified | Purpose |
|-------------|-------|----------|---------|
| 1 | `0x9db14a46007d806532F5e12d4496F44df6a4e0Dc` | ✅ | Protocol Admin/Deployer |

**Platform Fee**: 25 bps (0.25%)

### Make a deployment to Sepolia

This project includes an example Ignition module to deploy the contract. You can deploy this module to a locally simulated chain or to Sepolia.

To run the deployment to a local chain:

```shell
npx hardhat ignition deploy ignition/modules/Counter.ts
```

To run the deployment to Sepolia, you need an account with funds to send the transaction. The provided Hardhat configuration includes a Configuration Variable called `SEPOLIA_PRIVATE_KEY`, which you can use to set the private key of the account you want to use.

You can set the `SEPOLIA_PRIVATE_KEY` variable using the `hardhat-keystore` plugin or by setting it as an environment variable.

To set the `SEPOLIA_PRIVATE_KEY` config variable using `hardhat-keystore`:

```shell
npx hardhat keystore set SEPOLIA_PRIVATE_KEY
```

After setting the variable, you can run the deployment with the Sepolia network:

```shell
npx hardhat ignition deploy --network sepolia ignition/modules/Counter.ts
```
