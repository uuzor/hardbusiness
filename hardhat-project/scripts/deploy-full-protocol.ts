import { ethers } from "ethers";
import * as fs from "fs";
import "dotenv/config";

const USDC_ADDRESS = process.env.USDC_ADDRESS || "0x6D96174822f07b0B65Fd36fc94dD9C40F2F9e39d"; // Placeholder for testing
const TREASURY_ADDRESS = process.env.TREASURY_ADDRESS || "";
const PRIVATE_KEY = process.env.DEPLOYER_PRIVATE_KEY || "";

// Get network from command line
const NETWORK = process.env.HARDHAT_NETWORK || 
  process.argv.includes("arcTestnet") ? "arcTestnet" :
  process.argv.includes("polygonAmoy") ? "polygonAmoy" : "unknown";

// Select RPC URL based on network - use direct URLs
const RPC_URL = NETWORK === "arcTestnet" 
  ? "https://arc-testnet.drpc.org"
  : "https://rpc-amoy.polygon.technology";

// Helper to load artifact
function loadArtifact(name: string) {
  const artifact = JSON.parse(fs.readFileSync(`./artifacts/contracts/${name}.sol/${name}.json`, "utf-8"));
  return { abi: artifact.abi, bytecode: artifact.bytecode };
}

async function main() {
  console.log(`Deploying RWA/Trade Finance Protocol to ${NETWORK}...\n`);
  console.log(`RPC URL: ${RPC_URL}`);
  console.log(`Private Key loaded: ${PRIVATE_KEY ? 'Yes' : 'No'}`);

  const provider = new ethers.JsonRpcProvider(RPC_URL);
  const wallet = new ethers.Wallet(PRIVATE_KEY, provider);
  
  // Check balance
  const balance = await provider.getBalance(wallet.address);
  console.log(`Deploying with account: ${wallet.address}`);
  console.log(`Balance: ${ethers.formatEther(balance)} ETH\n`);

  // Get a fresh nonce - ensure no pending transactions
  let nonce = await provider.getTransactionCount(wallet.address, "pending");
  console.log(`Starting with nonce: ${nonce}\n`);

  // Helper to deploy with manual nonce
  const deployContract = async (name: string, artifact: any, args: any[] = [], options: any = {}) => {
    console.log(`   Deploying ${name}...`);
    const factory = new ethers.ContractFactory(artifact.abi, artifact.bytecode, wallet);
    const contract = await factory.deploy(...args, { ...options, nonce: nonce++ });
    await contract.waitForDeployment();
    const address = await contract.getAddress();
    console.log(`   ${name} deployed to: ${address}`);
    return contract;
  };

  // Helper to send transaction with manual nonce
  const sendTx = async (contract: any, method: string, args: any[], description: string) => {
    console.log(`   ${description}...`);
    const tx = await contract[method](...args, { nonce: nonce++ });
    const receipt = await tx.wait();
    console.log(`   ${description} confirmed`);
    return receipt;
  };

  // Define constants first
  const ZERO_ADDRESS = "0x0000000000000000000000000000000000000000";

  // Deploy Identity first (needed by VerificationRegistry and Reputation)
  // Identity constructor: (owner, registry) - registry can be set later
  console.log("1. Deploying Identity...");
  const idArtifact = loadArtifact("Identity");
  const identity = await deployContract("Identity", idArtifact, [wallet.address, ZERO_ADDRESS]);
  const identityAddress = await identity.getAddress();

  // Deploy VerificationRegistry
  console.log("2. Deploying VerificationRegistry...");
  const vrArtifact = loadArtifact("VerificationRegistry");
  const verification = await deployContract("VerificationRegistry", vrArtifact, [identityAddress]);
  const verificationAddress = await verification.getAddress();

  // Deploy FeeController
  console.log("3. Deploying FeeController...");
  const fcArtifact = loadArtifact("FeeController");
  const feeController = await deployContract("FeeController", fcArtifact, [TREASURY_ADDRESS || wallet.address]);
  const feeControllerAddress = await feeController.getAddress();

  // Deploy ArbitrationTemplate
  console.log("4. Deploying ArbitrationTemplate...");
  const arbArtifact = loadArtifact("ArbitrationTemplate");
  const arbitration = await deployContract("ArbitrationTemplate", arbArtifact);
  const arbitrationAddress = await arbitration.getAddress();

  // Deploy TemplateRegistry with address(0) as Reputation
  console.log("5. Deploying TemplateRegistry...");
  const trArtifact = loadArtifact("TemplateRegistry");
  const registry = await deployContract("TemplateRegistry", trArtifact, [ZERO_ADDRESS]);
  const registryAddress = await registry.getAddress();

  // Deploy Reputation (needs both Registry and Identity)
  console.log("6. Deploying Reputation...");
  const repArtifact = loadArtifact("Reputation");
  const reputation = await deployContract("Reputation", repArtifact, [registryAddress, identityAddress]);
  const reputationAddress = await reputation.getAddress();

  // Deploy AgreementTemplate
  console.log("7. Deploying AgreementTemplate...");
  const agArtifact = loadArtifact("AgreementTemplate");
  const agreementTemplate = await deployContract("AgreementTemplate", agArtifact, [
    reputationAddress, 
    registryAddress, 
    verificationAddress,
    identityAddress,
  ]);
  const agreementTemplateAddress = await agreementTemplate.getAddress();

  // Register and authorize AgreementTemplate
  console.log("   Registering AgreementTemplate...");
  await sendTx(registry, "registerTemplate", [agreementTemplateAddress, "Agreement Template"], "Register AgreementTemplate");
  await sendTx(registry, "authorizeTemplate", [agreementTemplateAddress], "Authorize AgreementTemplate");

  // Deploy EscrowSplitTemplate
  console.log("8. Deploying EscrowSplitTemplate...");
  const esArtifact = loadArtifact("EscrowSplitTemplate");
  const escrowTemplate = await deployContract("EscrowSplitTemplate", esArtifact, [
    reputationAddress, 
    registryAddress,
    verificationAddress,
    feeControllerAddress,
    arbitrationAddress,
    USDC_ADDRESS,
    identityAddress,
  ]);
  const escrowTemplateAddress = await escrowTemplate.getAddress();

  // Register and authorize EscrowSplitTemplate
  console.log("   Registering EscrowSplitTemplate...");
  await sendTx(registry, "registerTemplate", [escrowTemplateAddress, "Escrow Split Template"], "Register EscrowSplitTemplate");
  await sendTx(registry, "authorizeTemplate", [escrowTemplateAddress], "Authorize EscrowSplitTemplate");

  // Deploy InvoiceTemplate
  console.log("9. Deploying InvoiceTemplate...");
  const invArtifact = loadArtifact("InvoiceTemplate");
  const invoiceTemplate = await deployContract("InvoiceTemplate", invArtifact, [
    reputationAddress, 
    registryAddress,
    verificationAddress,
    USDC_ADDRESS,
    identityAddress,
  ]);
  const invoiceTemplateAddress = await invoiceTemplate.getAddress();

  // Register and authorize InvoiceTemplate
  console.log("   Registering InvoiceTemplate...");
  await sendTx(registry, "registerTemplate", [invoiceTemplateAddress, "Invoice Template"], "Register InvoiceTemplate");
  await sendTx(registry, "authorizeTemplate", [invoiceTemplateAddress], "Authorize InvoiceTemplate");

  // Deploy SubscriptionTemplate
  console.log("10. Deploying SubscriptionTemplate...");
  const subArtifact = loadArtifact("SubscriptionTemplate");
  const subscriptionTemplate = await deployContract("SubscriptionTemplate", subArtifact, [
    reputationAddress,
    registryAddress,
    verificationAddress,
    USDC_ADDRESS,
    identityAddress,
  ]);
  const subscriptionTemplateAddress = await subscriptionTemplate.getAddress();

  // Register and authorize SubscriptionTemplate
  console.log("   Registering SubscriptionTemplate...");
  await sendTx(registry, "registerTemplate", [subscriptionTemplateAddress, "Subscription Template"], "Register SubscriptionTemplate");
  await sendTx(registry, "authorizeTemplate", [subscriptionTemplateAddress], "Authorize SubscriptionTemplate");

  // Deploy RevenueShareTemplate
  console.log("11. Deploying RevenueShareTemplate...");
  const rsArtifact = loadArtifact("RevenueShareTemplate");
  const revenueShareTemplate = await deployContract("RevenueShareTemplate", rsArtifact, [
    reputationAddress,
    registryAddress,
    verificationAddress,
    USDC_ADDRESS,
    identityAddress,
  ]);
  const revenueShareTemplateAddress = await revenueShareTemplate.getAddress();

  // Register and authorize RevenueShareTemplate
  console.log("   Registering RevenueShareTemplate...");
  await sendTx(registry, "registerTemplate", [revenueShareTemplateAddress, "Revenue Share Template"], "Register RevenueShareTemplate");
  await sendTx(registry, "authorizeTemplate", [revenueShareTemplateAddress], "Authorize RevenueShareTemplate");

  console.log("\n========================================");
  console.log("PROTOCOL DEPLOYMENT COMPLETE");
  console.log("========================================\n");
  console.log(`Network: ${NETWORK}`);
  console.log("");
  console.log("Contract Addresses:");
  console.log(`  VerificationRegistry:  ${verificationAddress}`);
  console.log(`  FeeController:         ${feeControllerAddress}`);
  console.log(`  ArbitrationTemplate:   ${arbitrationAddress}`);
  console.log(`  Identity:              ${identityAddress}`);
  console.log(`  Reputation:            ${reputationAddress}`);
  console.log(`  TemplateRegistry:      ${registryAddress}`);
  console.log(`  AgreementTemplate:     ${agreementTemplateAddress}`);
  console.log(`  EscrowSplitTemplate:   ${escrowTemplateAddress}`);
  console.log(`  InvoiceTemplate:      ${invoiceTemplateAddress}`);
  console.log(`  SubscriptionTemplate: ${subscriptionTemplateAddress}`);
  console.log(`  RevenueShareTemplate:  ${revenueShareTemplateAddress}`);
  console.log(`  USDC:                 ${USDC_ADDRESS}`);
  console.log(`  Treasury:             ${TREASURY_ADDRESS || wallet.address}`);
  console.log("");
  console.log("Deployer: " + wallet.address);
  console.log("");

  // Save addresses to file
  const addresses = {
    network: NETWORK,
    verificationRegistry: verificationAddress,
    feeController: feeControllerAddress,
    arbitrationTemplate: arbitrationAddress,
    identity: identityAddress,
    reputation: reputationAddress,
    registry: registryAddress,
    agreementTemplate: agreementTemplateAddress,
    escrowTemplate: escrowTemplateAddress,
    invoiceTemplate: invoiceTemplateAddress,
    subscriptionTemplate: subscriptionTemplateAddress,
    revenueShareTemplate: revenueShareTemplateAddress,
    usdc: USDC_ADDRESS,
    treasury: TREASURY_ADDRESS || wallet.address,
    deployer: wallet.address,
  };

  fs.writeFileSync(`deployments-${NETWORK}.json`, JSON.stringify(addresses, null, 2));
  console.log(`Saved deployment addresses to deployments-${NETWORK}.json`);

  console.log("\nNext steps:");
  console.log("1. Verify contracts on explorer:");
  console.log(`   npx hardhat verify --network ${NETWORK} <contract_address> <constructor_args>`);
  console.log("2. Set platform fee: FeeController.setFeeBps(25) // 0.25%");
  console.log("3. Authorize arbitrators: ArbitrationTemplate.authorizeArbitrator(arb_address)");
  console.log("4. Set verification attestations for organizations");
  
  return addresses;
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
