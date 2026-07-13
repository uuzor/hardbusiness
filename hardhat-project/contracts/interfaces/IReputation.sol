// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/// @title IReputation
/// @notice Interface for the Reputation contract
interface IReputation {
    struct ReputationData {
        uint256 completedDeals;
        uint256 disputedDeals;
        uint256 financedDeals;
        uint256 totalVolume;
        uint256 score;
    }

    /// @notice Record a successful settlement
    /// @param identityId The identity ID of the party
    /// @param volume The deal volume in USDC (6 decimals)
    function recordSuccessfulSettlement(uint256 identityId, uint256 volume) external;

    /// @notice Record a disputed deal
    /// @param identityId The identity ID of the party
    function recordDispute(uint256 identityId) external;
    
    /// @notice Record a default (unpaid obligation)
    /// @param identityId The identity ID of the party
    function recordDefault(uint256 identityId) external;
    
    /// @notice Record a financed deal
    /// @param identityId The identity ID of the financier
    /// @param volume The financed volume in USDC
    function recordFinancedDeal(uint256 identityId, uint256 volume) external;
    
    /// @notice Get reputation data for an identity
    /// @param identityId The identity ID to query
    /// @return data The reputation data struct
    function getReputation(uint256 identityId) external view returns (ReputationData memory);

    /// @notice Check if a caller is an authorized template
    function isAuthorizedTemplate(address template) external view returns (bool);

    /// @notice Authorize a template contract
    function authorizeTemplate(address template) external;

    /// @notice Revoke template authorization
    function revokeTemplate(address template) external;
}
