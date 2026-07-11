import hre from "hardhat";

const USDC_ADDRESS = process.env.USDC_ADDRESS || "0x0000000000000000000000000000000000000000";

async function main() {
  console.log("Deploying RWA/Trade Finance Protocol...\n");

  // Deploy Identity
  console.log("1. Deploying Identity...");
  const Identity = await hre.ethers.getContractFactory("Identity");
  const identity = await Identity.deploy();
  await identity.waitForDeployment();
  const identityAddress = await identity.getAddress();
  console.log(`   Identity deployed to: ${identityAddress}`);

  // Deploy Reputation
  console.log("2. Deploying Reputation...");
  const Reputation = await hre.ethers.getContractFactory("Reputation");
  const reputation = await Reputation.deploy(identityAddress);
  await reputation.waitForDeployment();
  const reputationAddress = await reputation.getAddress();
  console.log(`   Reputation deployed to: ${reputationAddress}`);

  // Deploy TemplateRegistry
  console.log("3. Deploying TemplateRegistry...");
  const TemplateRegistry = await hre.ethers.getContractFactory("TemplateRegistry");
  const registry = await TemplateRegistry.deploy(reputationAddress);
  await registry.waitForDeployment();
  const registryAddress = await registry.getAddress();
  console.log(`   TemplateRegistry deployed to: ${registryAddress}`);

  // Deploy AgreementTemplate
  console.log("4. Deploying AgreementTemplate...");
  const AgreementTemplate = await hre.ethers.getContractFactory("AgreementTemplate");
  const agreementTemplate = await AgreementTemplate.deploy(reputationAddress, registryAddress);
  await agreementTemplate.waitForDeployment();
  const agreementTemplateAddress = await agreementTemplate.getAddress();
  console.log(`   AgreementTemplate deployed to: ${agreementTemplateAddress}`);

  // Register and authorize AgreementTemplate
  await registry.registerTemplate(agreementTemplateAddress, "Agreement Template");
  await registry.authorizeTemplate(agreementTemplateAddress);
  console.log("   AgreementTemplate registered and authorized");

  // Deploy EscrowSplitTemplate
  console.log("5. Deploying EscrowSplitTemplate...");
  const EscrowSplitTemplate = await hre.ethers.getContractFactory("EscrowSplitTemplate");
  const escrowTemplate = await EscrowSplitTemplate.deploy(reputationAddress, registryAddress, USDC_ADDRESS);
  await escrowTemplate.waitForDeployment();
  const escrowTemplateAddress = await escrowTemplate.getAddress();
  console.log(`   EscrowSplitTemplate deployed to: ${escrowTemplateAddress}`);

  // Register and authorize EscrowSplitTemplate
  await registry.registerTemplate(escrowTemplateAddress, "Escrow Split Template");
  await registry.authorizeTemplate(escrowTemplateAddress);
  console.log("   EscrowSplitTemplate registered and authorized");

  // Deploy InvoiceTemplate
  console.log("6. Deploying InvoiceTemplate...");
  const InvoiceTemplate = await hre.ethers.getContractFactory("InvoiceTemplate");
  const invoiceTemplate = await InvoiceTemplate.deploy(reputationAddress, registryAddress, USDC_ADDRESS);
  await invoiceTemplate.waitForDeployment();
  const invoiceTemplateAddress = await invoiceTemplate.getAddress();
  console.log(`   InvoiceTemplate deployed to: ${invoiceTemplateAddress}`);

  // Register and authorize InvoiceTemplate
  await registry.registerTemplate(invoiceTemplateAddress, "Invoice Template");
  await registry.authorizeTemplate(invoiceTemplateAddress);
  console.log("   InvoiceTemplate registered and authorized");

  console.log("\n========================================");
  console.log("PROTOCOL DEPLOYMENT COMPLETE");
  console.log("========================================\n");
  console.log("Contract Addresses:");
  console.log(`  Identity:           ${identityAddress}`);
  console.log(`  Reputation:         ${reputationAddress}`);
  console.log(`  TemplateRegistry:    ${registryAddress}`);
  console.log(`  AgreementTemplate:  ${agreementTemplateAddress}`);
  console.log(`  EscrowSplitTemplate: ${escrowTemplateAddress}`);
  console.log(`  InvoiceTemplate:     ${invoiceTemplateAddress}`);
  console.log(`  USDC:               ${USDC_ADDRESS}`);
  console.log("");

  // Export addresses for frontend/tests
  const addresses = {
    identity: identityAddress,
    reputation: reputationAddress,
    registry: registryAddress,
    agreementTemplate: agreementTemplateAddress,
    escrowTemplate: escrowTemplateAddress,
    invoiceTemplate: invoiceTemplateAddress,
    usdc: USDC_ADDRESS,
  };

  console.log("You can save these addresses in a config file for your frontend/dapp.");
  
  return addresses;
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
