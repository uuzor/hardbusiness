import { ethers } from "ethers";
import * as fs from "fs";
import "dotenv/config";

const DEPLOYMENT_FILE = "deployments-arcTestnet.json";
const NETWORK = "arcTestnet";
const RPC_URL = "https://arc-testnet.drpc.org";
const PRIVATE_KEY = process.env.DEPLOYER_PRIVATE_KEY || "";

async function main() {
  console.log("Post-Deployment Setup for RWA Protocol\n");
  
  // Load deployment addresses
  const deployments = JSON.parse(fs.readFileSync(DEPLOYMENT_FILE, "utf-8"));
  
  const provider = new ethers.JsonRpcProvider(RPC_URL);
  const wallet = new ethers.Wallet(PRIVATE_KEY, provider);
  
  console.log(`Connected as: ${wallet.address}\n`);

  // Load contract ABIs
  const loadArtifact = (name: string) => {
    return JSON.parse(fs.readFileSync(`./artifacts/contracts/${name}.sol/${name}.json`, "utf-8")).abi;
  };

  const identity = new ethers.Contract(deployments.identity, loadArtifact("Identity"), wallet);
  const verification = new ethers.Contract(deployments.verificationRegistry, loadArtifact("VerificationRegistry"), wallet);
  const feeController = new ethers.Contract(deployments.feeController, loadArtifact("FeeController"), wallet);

  // 1. Register sample identities
  console.log("1. Registering sample identities...");
  
  const sampleAddresses = [
    { address: wallet.address, companyHash: ethers.id("Company_A_documents") },
    { address: "0x8626f6940E2eb28930eFb4CeF496B71d9F1A93bE", companyHash: ethers.id("Company_B_documents") },
    { address: "0xdD2FD4581271e230360230F9337D5c0430Bf44C0", companyHash: ethers.id("Company_C_documents") },
  ];

  const registeredIdentities: { address: string; identityId: number }[] = [];
  
  for (const sample of sampleAddresses) {
    try {
      // Check if already registered
      const existingId = await identity.getIdentityByOwner(sample.address).catch(() => null);
      if (existingId && existingId.id && existingId.id.toString() !== "0") {
        console.log(`   ${sample.address} already has identity ID: ${existingId.id}`);
        registeredIdentities.push({ address: sample.address, identityId: Number(existingId.id) });
      } else {
        // Self-register
        const tx = await identity.selfRegister(sample.companyHash);
        await tx.wait();
        
        // Get the identity ID
        const idData = await identity.getIdentityByOwner(sample.address);
        console.log(`   Registered: ${sample.address} -> Identity ID: ${idData.id}`);
        registeredIdentities.push({ address: sample.address, identityId: Number(idData.id) });
      }
    } catch (e: any) {
      console.log(`   Error registering ${sample.address}: ${e.message}`);
    }
  }

  // 2. Set verification attestations
  console.log("\n2. Setting up verification attestations...");
  
  const ONE_YEAR = 365 * 24 * 60 * 60;
  const expiry = Math.floor(Date.now() / 1000) + ONE_YEAR;
  
  for (const { address, identityId } of registeredIdentities) {
    try {
      // Check if already verified
      const isAlreadyVerified = await verification.isVerified(identityId);
      if (isAlreadyVerified) {
        console.log(`   Identity ID ${identityId} already verified`);
        continue;
      }
      
      // Encode attestation struct manually
      const attestation = {
        claim: ethers.id("kyc_verified"),
        issuer: wallet.address,
        issuedAt: Math.floor(Date.now() / 1000),
        expiresAt: expiry,
        revoked: false
      };
      
      const tx = await verification.setAttestation(identityId, attestation);
      await tx.wait();
      console.log(`   Attested Identity ID ${identityId} (${address})`);
    } catch (e: any) {
      console.log(`   Error attesting identity ${identityId}: ${e.message || e.reason || e}`);
    }
  }

  // 3. Set platform fee
  console.log("\n3. Setting platform fee...");
  try {
    const FEE_BPS = 25; // 0.25%
    const tx = await feeController.setFeeBps(FEE_BPS);
    await tx.wait();
    console.log(`   Platform fee set to ${FEE_BPS} bps (${FEE_BPS / 100}%)`);
  } catch (e: any) {
    console.log(`   Error setting fee: ${e.message}`);
  }

  // Summary
  console.log("\n========================================");
  console.log("POST-DEPLOYMENT SETUP COMPLETE");
  console.log("========================================\n");
  
  console.log("Registered Identities:");
  for (const { address, identityId } of registeredIdentities) {
    console.log(`  Identity ID ${identityId}: ${address}`);
  }
  
  console.log("\nNext steps:");
  console.log("1. Use Identity IDs in templates for reputation tracking");
  console.log("2. Call VerificationRegistry.isVerified(identityId) to check KYC status");
  console.log("3. Update FeeController for different fee structures if needed");
  console.log("4. Authorize arbitrators via ArbitrationTemplate.authorizeArbitrator()");
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
