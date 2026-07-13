// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/// @title IIdentity
/// @notice Interface for the Identity contract
interface IIdentity {
    struct IdentityData {
        uint256 id;
        address owner;
        bytes32 companyHash;
        bool active;
        uint256 registeredAt;
    }

    /// @notice Contract owner
    function owner() external view returns (address);

    /// @notice Registry address
    function registry() external view returns (address);

    /// @notice Whether registration is paused
    function registrationPaused() external view returns (bool);

    /// @notice Register a new organizational identity (admin/registry only)
    function registerIdentity(address owner, bytes32 companyHash) external returns (uint256);

    /// @notice Self-register a new organizational identity
    function selfRegister(bytes32 companyHash) external returns (uint256);

    /// @notice Deactivate an identity
    function deactivateIdentity(uint256 identityId) external;

    /// @notice Reactivate an identity (admin/registry only)
    function reactivateIdentity(uint256 identityId, bytes32 companyHash) external;

    /// @notice Update company information hash
    function updateCompanyHash(bytes32 newHash) external;

    /// @notice Transfer identity ownership to another address
    function transferIdentityOwnership(address newOwner) external;

    /// @notice Transfer contract ownership
    function transferOwnership(address newOwner) external;

    /// @notice Set the registry address
    function setRegistry(address newRegistry) external;

    /// @notice Pause or unpause registration
    function setRegistrationPaused(bool paused) external;

    /// @notice Get identity data by ID
    function getIdentity(uint256 id) external view returns (IdentityData memory);

    /// @notice Get identity by owner address
    function getIdentityByOwner(address account) external view returns (IdentityData memory);

    /// @notice Check if an address has an active identity
    function isActiveIdentity(address account) external view returns (bool);

    /// @notice Get the total number of identities
    function getIdentityCount() external view returns (uint256);
}
