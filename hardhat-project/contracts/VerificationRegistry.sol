// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {IVerification} from "./interfaces/IVerification.sol";
import {IIdentity} from "./interfaces/IIdentity.sol";

/// @title VerificationRegistry
/// @notice On-chain mirror of backend KYC verification
/// @dev Stores attestations issued by backend-controlled wallet
/// @dev Keeps real KYC data in encrypted Postgres/IPFS, contract only has yes/no
/// @dev Tracks verification by identityId, not by address
contract VerificationRegistry is IVerification {
    /// @notice Mapping from identity ID to attestation
    mapping(uint256 => Attestation) private _attestations;

    /// @notice Identity contract for verifying identity ownership
    IIdentity public immutable IDENTITY;

    /// @notice Protocol owner - can set/revoke attestations
    address public owner;

    /// @notice Emitted when attestation is set
    event AttestationSet(
        uint256 indexed identityId,
        bytes32 claim,
        address indexed issuer,
        uint256 expiresAt
    );

    /// @notice Emitted when attestation is revoked
    event AttestationRevoked(uint256 indexed identityId);

    /// @notice Constructor
    /// @param identity Address of the Identity contract
    constructor(address identity) {
        require(identity != address(0), "VerificationRegistry: identity is zero address");
        IDENTITY = IIdentity(identity);
        owner = msg.sender;
    }

    /// @notice Modifier to restrict to owner only
    modifier onlyOwner() {
        require(msg.sender == owner, "VerificationRegistry: caller is not owner");
        _;
    }

    /// @notice Transfer ownership
    /// @param newOwner Address of the new owner
    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "VerificationRegistry: new owner is zero address");
        owner = newOwner;
    }

    /// @notice Set an attestation for an organization (owner/backend only)
    /// @param identityId The identity ID of the organization
    /// @param attestation The attestation data
    function setAttestation(uint256 identityId, Attestation calldata attestation) external onlyOwner {
        require(identityId != 0, "VerificationRegistry: identityId is zero");
        require(attestation.expiresAt > block.timestamp, "VerificationRegistry: expiresAt must be in future");
        require(attestation.issuer != address(0), "VerificationRegistry: issuer is zero address");

        // Verify the identity exists and is active
        IIdentity.IdentityData memory identity = IDENTITY.getIdentity(identityId);
        require(identity.id == identityId, "VerificationRegistry: identity does not exist");
        require(identity.active, "VerificationRegistry: identity is not active");

        _attestations[identityId] = Attestation({
            claim: attestation.claim,
            issuer: attestation.issuer,
            issuedAt: block.timestamp,
            expiresAt: attestation.expiresAt,
            revoked: false
        });

        emit AttestationSet(identityId, attestation.claim, attestation.issuer, attestation.expiresAt);
    }

    /// @notice Revoke an attestation (owner/backend only)
    /// @param identityId The identity ID of the organization
    function revokeAttestation(uint256 identityId) external onlyOwner {
        require(identityId != 0, "VerificationRegistry: identityId is zero");
        require(_attestations[identityId].issuedAt != 0, "VerificationRegistry: attestation not found");
        
        _attestations[identityId].revoked = true;

        emit AttestationRevoked(identityId);
    }

    /// @notice Check if an organization is verified
    /// @param identityId The identity ID of the organization
    /// @return verified True if the organization has a valid attestation
    function isVerified(uint256 identityId) external view returns (bool verified) {
        Attestation memory att = _attestations[identityId];
        return !att.revoked && att.expiresAt > block.timestamp && att.issuedAt != 0;
    }

    /// @notice Get attestation for an organization
    /// @param identityId The identity ID of the organization
    /// @return attestation The attestation data
    function getAttestation(uint256 identityId) external view returns (Attestation memory attestation) {
        return _attestations[identityId];
    }
}
