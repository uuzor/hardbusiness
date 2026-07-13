// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {IIdentity} from "./interfaces/IIdentity.sol";

/// @title Identity
/// @notice Non-transferable organizational passport
/// @dev Each organization gets one identity tied to their wallet address
/// @dev Access control: Admin can register identities, verify them, and manage the registry
contract Identity is IIdentity {
    /// @notice Mapping from identity ID to identity data
    mapping(uint256 => IdentityData) private _identities;

    /// @notice Mapping from owner address to identity ID
    mapping(address => uint256) private _ownerToId;

    /// @notice Total count of identities
    uint256 private _identityCount;

    /// @notice Contract owner - can register identities and manage roles
    address public owner;

    /// @notice Registry address - can mark identities as verified
    address public registry;

    /// @notice Whether registration is paused
    bool public registrationPaused;

    /// @notice Emitted when a new identity is registered
    event IdentityRegistered(uint256 indexed id, address indexed owner, bytes32 companyHash);

    /// @notice Emitted when an identity is deactivated
    event IdentityDeactivated(uint256 indexed id);

    /// @notice Emitted when an identity is reactivated
    event IdentityReactivated(uint256 indexed id, bytes32 companyHash);

    /// @notice Emitted when company hash is updated
    event CompanyHashUpdated(uint256 indexed id, bytes32 oldHash, bytes32 newHash);

    /// @notice Emitted when ownership is transferred
    event OwnershipTransferred(address indexed oldOwner, address indexed newOwner);

    /// @notice Emitted when registry is set
    event RegistrySet(address indexed oldRegistry, address indexed newRegistry);

    /// @notice Emitted when registration pause state changes
    event RegistrationPausedSet(bool paused);

    /// @notice Modifier to restrict to owner only
    modifier onlyOwner() {
        require(msg.sender == owner, "Identity: caller is not owner");
        _;
    }

    /// @notice Modifier to restrict to owner or registry
    modifier onlyOwnerOrRegistry() {
        require(msg.sender == owner || msg.sender == registry, "Identity: caller is not owner or registry");
        _;
    }

    /// @notice Modifier to check if registration is not paused
    modifier whenRegistrationNotPaused() {
        require(!registrationPaused, "Identity: registration is paused");
        _;
    }

    /// @notice Constructor
    /// @param initialOwner The initial owner address
    /// @param initialRegistry The initial registry address (can be zero)
    constructor(address initialOwner, address initialRegistry) {
        require(initialOwner != address(0), "Identity: owner is zero address");
        owner = initialOwner;
        registry = initialRegistry;
        registrationPaused = false;
    }

    /// @notice Register a new organizational identity
    /// @dev Only owner or registry can register identities (KYC workflow)
    /// @param ownerAddress The address that will own this identity
    /// @param companyHash IPFS hash or similar reference to company documents
    /// @return id The newly created identity ID
    function registerIdentity(address ownerAddress, bytes32 companyHash) external onlyOwnerOrRegistry whenRegistrationNotPaused returns (uint256 id) {
        require(ownerAddress != address(0), "Identity: owner is zero address");
        require(companyHash != bytes32(0), "Identity: companyHash cannot be zero");
        require(_ownerToId[ownerAddress] == 0, "Identity: already registered");

        _identityCount++;
        id = _identityCount;

        _identities[id] = IdentityData({
            id: id,
            owner: ownerAddress,
            companyHash: companyHash,
            active: true,
            registeredAt: block.timestamp
        });

        _ownerToId[ownerAddress] = id;

        emit IdentityRegistered(id, ownerAddress, companyHash);
    }

    /// @notice Self-register a new organizational identity
    /// @dev For open registration mode - anyone can register themselves
    /// @param companyHash IPFS hash or similar reference to company documents
    /// @return id The newly created identity ID
    function selfRegister(bytes32 companyHash) external whenRegistrationNotPaused returns (uint256 id) {
        require(companyHash != bytes32(0), "Identity: companyHash cannot be zero");
        require(_ownerToId[msg.sender] == 0, "Identity: already registered");

        _identityCount++;
        id = _identityCount;

        _identities[id] = IdentityData({
            id: id,
            owner: msg.sender,
            companyHash: companyHash,
            active: true,
            registeredAt: block.timestamp
        });

        _ownerToId[msg.sender] = id;

        emit IdentityRegistered(id, msg.sender, companyHash);
    }

    /// @notice Deactivate an identity
    /// @dev Admin can deactivate any identity; owner can deactivate their own
    /// @param identityId The identity ID to deactivate
    function deactivateIdentity(uint256 identityId) external {
        require(identityId != 0 && identityId <= _identityCount, "Identity: invalid identityId");
        require(_identities[identityId].active, "Identity: already inactive");
        
        // Owner or registry can deactivate, or owner of the identity
        address identityOwner = _identities[identityId].owner;
        require(
            msg.sender == owner || 
            msg.sender == registry || 
            msg.sender == identityOwner,
            "Identity: not authorized to deactivate"
        );

        _identities[identityId].active = false;

        emit IdentityDeactivated(identityId);
    }

    /// @notice Reactivate an identity (admin only)
    /// @param identityId The identity ID to reactivate
    /// @param companyHash Updated company hash (in case documents changed)
    function reactivateIdentity(uint256 identityId, bytes32 companyHash) external onlyOwnerOrRegistry {
        require(identityId != 0 && identityId <= _identityCount, "Identity: invalid identityId");
        require(!_identities[identityId].active, "Identity: already active");
        require(companyHash != bytes32(0), "Identity: companyHash cannot be zero");

        _identities[identityId].active = true;
        _identities[identityId].companyHash = companyHash;

        emit IdentityReactivated(identityId, companyHash);
    }

    /// @notice Update company information hash (owner only)
    /// @param newHash New IPFS hash or reference
    function updateCompanyHash(bytes32 newHash) external {
        uint256 id = _ownerToId[msg.sender];
        require(id != 0, "Identity: not registered");
        require(newHash != bytes32(0), "Identity: companyHash cannot be zero");

        bytes32 oldHash = _identities[id].companyHash;
        _identities[id].companyHash = newHash;

        emit CompanyHashUpdated(id, oldHash, newHash);
    }

    /// @notice Transfer ownership of an identity (owner only)
    /// @param newOwner The new owner address
    function transferIdentityOwnership(address newOwner) external {
        require(newOwner != address(0), "Identity: new owner is zero address");
        uint256 id = _ownerToId[msg.sender];
        require(id != 0, "Identity: not registered");
        require(_ownerToId[newOwner] == 0, "Identity: new owner already has identity");

        // Check new owner doesn't already have an identity
        _identities[id].owner = newOwner;
        _ownerToId[newOwner] = id;
        _ownerToId[msg.sender] = 0;

        emit IdentityRegistered(id, newOwner, _identities[id].companyHash);
    }

    /// @notice Transfer contract ownership
    /// @param newOwner The new owner address
    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "Identity: new owner is zero address");
        address oldOwner = owner;
        owner = newOwner;
        emit OwnershipTransferred(oldOwner, newOwner);
    }

    /// @notice Set the registry address
    /// @param newRegistry The new registry address
    function setRegistry(address newRegistry) external onlyOwner {
        address oldRegistry = registry;
        registry = newRegistry;
        emit RegistrySet(oldRegistry, newRegistry);
    }

    /// @notice Pause or unpause registration
    /// @param paused Whether to pause registration
    function setRegistrationPaused(bool paused) external onlyOwner {
        registrationPaused = paused;
        emit RegistrationPausedSet(paused);
    }

    /// @notice Get identity data by ID
    /// @param id The identity ID
    /// @return data The identity data struct
    function getIdentity(uint256 id) external view returns (IdentityData memory data) {
        require(id != 0 && id <= _identityCount, "Identity: invalid id");
        return _identities[id];
    }

    /// @notice Get identity by owner address
    /// @param account The owner's address
    /// @return data The identity data struct
    function getIdentityByOwner(address account) external view returns (IdentityData memory data) {
        uint256 id = _ownerToId[account];
        require(id != 0, "Identity: owner has no identity");
        return _identities[id];
    }

    /// @notice Check if an address has an active identity
    /// @param account The address to check
    /// @return isActive True if the address has an active identity
    function isActiveIdentity(address account) external view returns (bool isActive) {
        uint256 id = _ownerToId[account];
        if (id == 0) return false;
        return _identities[id].active;
    }

    /// @notice Get the total number of identities
    /// @return count Total registered identities
    function getIdentityCount() external view returns (uint256 count) {
        return _identityCount;
    }
}
