// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import "../contracts/Identity.sol";

contract IdentityTest is Test {
    Identity public identity;
    
    address public admin = address(0x1);
    address public owner1 = address(0x2);
    address public owner2 = address(0x3);
    address public registry = address(0x4);
    
    bytes32 public constant COMPANY_HASH_1 = bytes32(uint256(1));
    bytes32 public constant COMPANY_HASH_2 = bytes32(uint256(2));
    
    function setUp() public {
        identity = new Identity(admin, address(0)); // admin, no registry initially
    }
    
    // ===== Constructor Tests =====
    
    function test_Constructor() public {
        assertEq(identity.owner(), admin);
        assertEq(identity.registry(), address(0));
        assertFalse(identity.registrationPaused());
    }
    
    // ===== Admin Registration Tests =====
    
    function test_AdminRegisterIdentity() public {
        vm.prank(admin);
        uint256 id = identity.registerIdentity(owner1, COMPANY_HASH_1);
        
        assertEq(id, 1);
        
        IIdentity.IdentityData memory data = identity.getIdentity(id);
        assertEq(data.owner, owner1);
        assertEq(data.companyHash, COMPANY_HASH_1);
        assertTrue(data.active);
    }
    
    function test_AdminRegisterMultipleIdentities() public {
        vm.prank(admin);
        uint256 id1 = identity.registerIdentity(owner1, COMPANY_HASH_1);
        
        vm.prank(admin);
        uint256 id2 = identity.registerIdentity(owner2, COMPANY_HASH_2);
        
        assertEq(id1, 1);
        assertEq(id2, 2);
    }
    
    function test_RevertOnNonAdminRegister() public {
        vm.prank(owner1);
        vm.expectRevert("Identity: caller is not owner or registry");
        identity.registerIdentity(owner1, COMPANY_HASH_1);
    }
    
    // ===== Self-Registration Tests =====
    
    function test_SelfRegister() public {
        vm.prank(owner1);
        uint256 id = identity.selfRegister(COMPANY_HASH_1);
        
        assertEq(id, 1);
        
        IIdentity.IdentityData memory data = identity.getIdentity(id);
        assertEq(data.owner, owner1);
        assertEq(data.companyHash, COMPANY_HASH_1);
        assertTrue(data.active);
    }
    
    function test_RevertOnDuplicateSelfRegistration() public {
        vm.prank(owner1);
        identity.selfRegister(COMPANY_HASH_1);
        
        vm.prank(owner1);
        vm.expectRevert("Identity: already registered");
        identity.selfRegister(COMPANY_HASH_2);
    }
    
    // ===== Registry Registration Tests =====
    
    function test_RegistryCanRegister() public {
        vm.prank(admin);
        identity.setRegistry(registry);
        
        vm.prank(registry);
        uint256 id = identity.registerIdentity(owner1, COMPANY_HASH_1);
        
        assertEq(id, 1);
    }
    
    // ===== Deactivation Tests =====
    
    function test_DeactivateByOwner() public {
        vm.prank(owner1);
        uint256 id = identity.selfRegister(COMPANY_HASH_1);
        
        vm.prank(owner1);
        identity.deactivateIdentity(id);
        
        IIdentity.IdentityData memory data = identity.getIdentity(id);
        assertFalse(data.active);
    }
    
    function test_AdminCanDeactivateAny() public {
        vm.prank(owner1);
        uint256 id = identity.selfRegister(COMPANY_HASH_1);
        
        vm.prank(admin);
        identity.deactivateIdentity(id);
        
        IIdentity.IdentityData memory data = identity.getIdentity(id);
        assertFalse(data.active);
    }
    
    function test_RevertOnDeactivateNotAuthorized() public {
        vm.prank(owner1);
        uint256 id = identity.selfRegister(COMPANY_HASH_1);
        
        vm.prank(owner2);
        vm.expectRevert("Identity: not authorized to deactivate");
        identity.deactivateIdentity(id);
    }
    
    function test_RevertOnDeactivateInvalidId() public {
        vm.prank(admin);
        vm.expectRevert("Identity: caller is not owner or registry");
        identity.deactivateIdentity(999);
    }
    
    // ===== Reactivation Tests =====
    
    function test_ReactivateByAdmin() public {
        vm.prank(owner1);
        uint256 id = identity.selfRegister(COMPANY_HASH_1);
        
        vm.prank(owner1);
        identity.deactivateIdentity(id);
        
        vm.prank(admin);
        identity.reactivateIdentity(id, COMPANY_HASH_2);
        
        IIdentity.IdentityData memory data = identity.getIdentity(id);
        assertTrue(data.active);
        assertEq(data.companyHash, COMPANY_HASH_2);
    }
    
    // ===== Company Hash Update Tests =====
    
    function test_UpdateCompanyHash() public {
        vm.prank(owner1);
        uint256 id = identity.selfRegister(COMPANY_HASH_1);
        
        vm.prank(owner1);
        identity.updateCompanyHash(COMPANY_HASH_2);
        
        IIdentity.IdentityData memory data = identity.getIdentity(id);
        assertEq(data.companyHash, COMPANY_HASH_2);
    }
    
    // ===== Ownership Transfer Tests =====
    
    function test_TransferContractOwnership() public {
        vm.prank(admin);
        identity.transferOwnership(owner1);
        
        assertEq(identity.owner(), owner1);
    }
    
    function test_TransferIdentityOwnership() public {
        vm.prank(owner1);
        uint256 id = identity.selfRegister(COMPANY_HASH_1);
        
        vm.prank(owner1);
        identity.transferIdentityOwnership(owner2);
        
        IIdentity.IdentityData memory data = identity.getIdentity(id);
        assertEq(data.owner, owner2);
        
        // Owner1 should no longer have identity
        vm.expectRevert("Identity: not registered");
        identity.getIdentityByOwner(owner1);
    }
    
    // ===== Registry Tests =====
    
    function test_SetRegistry() public {
        vm.prank(admin);
        identity.setRegistry(registry);
        
        assertEq(identity.registry(), registry);
    }
    
    // ===== Pause Tests =====
    
    function test_PauseRegistration() public {
        vm.prank(admin);
        identity.setRegistrationPaused(true);
        
        assertTrue(identity.registrationPaused());
        
        vm.prank(owner1);
        vm.expectRevert("Identity: registration is paused");
        identity.selfRegister(COMPANY_HASH_1);
    }
    
    // ===== View Functions Tests =====
    
    function test_GetIdentityByOwner() public {
        vm.prank(owner1);
        uint256 id = identity.selfRegister(COMPANY_HASH_1);
        
        IIdentity.IdentityData memory data = identity.getIdentityByOwner(owner1);
        assertEq(data.id, id);
        assertEq(data.owner, owner1);
    }
    
    function test_RevertOnGetIdentityByOwnerNotRegistered() public {
        vm.expectRevert("Identity: owner has no identity");
        identity.getIdentityByOwner(owner1);
    }
    
    function test_IsActiveIdentity() public {
        vm.prank(owner1);
        identity.selfRegister(COMPANY_HASH_1);
        
        assertTrue(identity.isActiveIdentity(owner1));
        assertFalse(identity.isActiveIdentity(owner2));
    }
    
    function test_GetIdentityCount() public {
        assertEq(identity.getIdentityCount(), 0);
        
        vm.prank(owner1);
        identity.selfRegister(COMPANY_HASH_1);
        assertEq(identity.getIdentityCount(), 1);
        
        vm.prank(owner2);
        identity.selfRegister(COMPANY_HASH_2);
        assertEq(identity.getIdentityCount(), 2);
    }
}
