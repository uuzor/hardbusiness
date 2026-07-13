// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import "../contracts/Reputation.sol";
import "../contracts/TemplateRegistry.sol";
import "../contracts/Identity.sol";

contract ReputationTest is Test {
    Reputation public reputation;
    TemplateRegistry public registry;
    Identity public identity;
    
    address public owner = address(0x1);
    address public template = address(0x2);
    uint256 public partyIdentityId = 1;
    uint256 public otherIdentityId = 2;
    
    function setUp() public {
        // Deploy registry first with placeholder reputation
        registry = new TemplateRegistry(address(0));
        // Deploy identity
        identity = new Identity(address(this), address(registry));
        // Deploy reputation with the registry and identity
        reputation = new Reputation(address(registry), address(identity));
    }

    function _authorizeTemplateInReputation() internal {
        vm.prank(address(registry));
        reputation.authorizeTemplate(template);
    }
    
    function test_RecordSuccessfulSettlement() public {
        _authorizeTemplateInReputation();
        
        vm.prank(template);
        reputation.recordSuccessfulSettlement(partyIdentityId, 1000e6);
        
        IReputation.ReputationData memory rep = reputation.getReputation(partyIdentityId);
        assertEq(rep.completedDeals, 1);
        assertEq(rep.totalVolume, 1000e6);
        assertEq(rep.score, 10); // 1 * 10 - 0 * 30
    }
    
    function test_RecordMultipleSuccessfulSettlements() public {
        _authorizeTemplateInReputation();
        
        vm.prank(template);
        reputation.recordSuccessfulSettlement(partyIdentityId, 1000e6);
        
        vm.prank(template);
        reputation.recordSuccessfulSettlement(partyIdentityId, 2000e6);
        
        IReputation.ReputationData memory rep = reputation.getReputation(partyIdentityId);
        assertEq(rep.completedDeals, 2);
        assertEq(rep.totalVolume, 3000e6);
        assertEq(rep.score, 20); // 2 * 10 - 0 * 30
    }
    
    function test_RecordDispute() public {
        _authorizeTemplateInReputation();
        
        vm.prank(template);
        reputation.recordDispute(partyIdentityId);
        
        IReputation.ReputationData memory rep = reputation.getReputation(partyIdentityId);
        assertEq(rep.disputedDeals, 1);
        assertEq(rep.score, 0); // 0 * 10 - 1 * 30
    }
    
    function test_RecordDefault() public {
        _authorizeTemplateInReputation();
        
        vm.prank(template);
        reputation.recordDefault(partyIdentityId);
        
        IReputation.ReputationData memory rep = reputation.getReputation(partyIdentityId);
        assertEq(rep.disputedDeals, 1);
        assertEq(rep.score, 0); // 0 * 10 - 1 * 30
    }
    
    function test_RecordFinancedDeal() public {
        _authorizeTemplateInReputation();
        
        vm.prank(template);
        reputation.recordFinancedDeal(partyIdentityId, 5000e6);
        
        IReputation.ReputationData memory rep = reputation.getReputation(partyIdentityId);
        assertEq(rep.financedDeals, 1);
        assertEq(rep.totalVolume, 5000e6);
        assertEq(rep.score, 10); // 1 * 10 - 0 * 30
    }
    
    function test_ReputationWithCompletedAndDisputes() public {
        _authorizeTemplateInReputation();
        
        // 5 successful deals
        for (uint256 i = 0; i < 5; i++) {
            vm.prank(template);
            reputation.recordSuccessfulSettlement(partyIdentityId, 1000e6);
        }
        
        // 1 disputed deal
        vm.prank(template);
        reputation.recordDispute(partyIdentityId);
        
        IReputation.ReputationData memory rep = reputation.getReputation(partyIdentityId);
        assertEq(rep.completedDeals, 5);
        assertEq(rep.disputedDeals, 1);
        assertEq(rep.score, 20); // 5 * 10 - 1 * 30 = 20
    }
    
    function test_OnlyAuthorizedTemplateCanUpdate() public {
        // Try without authorization - should fail
        vm.prank(address(0x99));
        vm.expectRevert("Reputation: caller not authorized");
        reputation.recordSuccessfulSettlement(partyIdentityId, 1000e6);
    }
    
    function test_AuthorizeAndRevokeTemplate() public {
        // Authorize
        vm.prank(address(registry));
        reputation.authorizeTemplate(template);
        assertTrue(reputation.isAuthorizedTemplate(template));
        
        // Revoke
        vm.prank(address(registry));
        reputation.revokeTemplate(template);
        assertFalse(reputation.isAuthorizedTemplate(template));
    }
    
    function test_SeparateIdentitiesHaveSeparateReputations() public {
        _authorizeTemplateInReputation();
        
        // Record for partyIdentityId
        vm.prank(template);
        reputation.recordSuccessfulSettlement(partyIdentityId, 1000e6);
        
        // Record for otherIdentityId
        vm.prank(template);
        reputation.recordSuccessfulSettlement(otherIdentityId, 2000e6);
        
        IReputation.ReputationData memory rep1 = reputation.getReputation(partyIdentityId);
        IReputation.ReputationData memory rep2 = reputation.getReputation(otherIdentityId);
        
        assertEq(rep1.completedDeals, 1);
        assertEq(rep1.totalVolume, 1000e6);
        assertEq(rep2.completedDeals, 1);
        assertEq(rep2.totalVolume, 2000e6);
    }
}
