// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {IReputation} from "./interfaces/IReputation.sol";
import {IIdentity} from "./interfaces/IIdentity.sol";

/// @title Reputation
/// @notice Credit history that survives every deal
/// @dev Only authorized template contracts can update reputation
/// @dev Tracks reputation by identityId, not by address
contract Reputation is IReputation {
    /// @notice Mapping from identity ID to reputation data
    mapping(uint256 => ReputationData) private _reputation;

    /// @notice Set of authorized template contracts
    mapping(address => bool) private _authorizedTemplates;

    /// @notice Registry contract that can authorize templates
    address public immutable REGISTRY;

    /// @notice Identity contract for resolving addresses to identities
    IIdentity public immutable IDENTITY;

    /// @notice Emitted when reputation is updated
    event ReputationUpdated(
        uint256 indexed identityId,
        uint256 completedDeals,
        uint256 disputedDeals,
        uint256 financedDeals,
        uint256 totalVolume,
        uint256 score
    );

    /// @notice Emitted when a template is authorized
    event TemplateAuthorized(address indexed template);

    /// @notice Emitted when a template authorization is revoked
    event TemplateRevoked(address indexed template);

    /// @notice Constructor
    /// @param registry Address of the TemplateRegistry contract
    /// @param identity Address of the Identity contract
    constructor(address registry, address identity) {
        require(registry != address(0), "Reputation: registry is zero address");
        require(identity != address(0), "Reputation: identity is zero address");
        REGISTRY = registry;
        IDENTITY = IIdentity(identity);
    }

    /// @notice Record a successful settlement
    /// @param identityId The identity ID of the party
    /// @param volume The deal volume in USDC (6 decimals)
    function recordSuccessfulSettlement(uint256 identityId, uint256 volume) external {
        require(_authorizedTemplates[msg.sender], "Reputation: caller not authorized");
        require(identityId != 0, "Reputation: identityId is zero");

        _reputation[identityId].completedDeals++;
        _reputation[identityId].totalVolume += volume;
        _reputation[identityId].score = _calculateScore(_reputation[identityId]);

        emit ReputationUpdated(
            identityId,
            _reputation[identityId].completedDeals,
            _reputation[identityId].disputedDeals,
            _reputation[identityId].financedDeals,
            _reputation[identityId].totalVolume,
            _reputation[identityId].score
        );
    }

    /// @notice Record a disputed deal
    /// @param identityId The identity ID of the party
    function recordDispute(uint256 identityId) external {
        require(_authorizedTemplates[msg.sender], "Reputation: caller not authorized");
        require(identityId != 0, "Reputation: identityId is zero");

        _reputation[identityId].disputedDeals++;
        _reputation[identityId].score = _calculateScore(_reputation[identityId]);

        emit ReputationUpdated(
            identityId,
            _reputation[identityId].completedDeals,
            _reputation[identityId].disputedDeals,
            _reputation[identityId].financedDeals,
            _reputation[identityId].totalVolume,
            _reputation[identityId].score
        );
    }

    /// @notice Record a default (unpaid obligation)
    /// @param identityId The identity ID of the party
    function recordDefault(uint256 identityId) external {
        require(_authorizedTemplates[msg.sender], "Reputation: caller not authorized");
        require(identityId != 0, "Reputation: identityId is zero");

        _reputation[identityId].disputedDeals++;
        _reputation[identityId].score = _calculateScore(_reputation[identityId]);

        emit ReputationUpdated(
            identityId,
            _reputation[identityId].completedDeals,
            _reputation[identityId].disputedDeals,
            _reputation[identityId].financedDeals,
            _reputation[identityId].totalVolume,
            _reputation[identityId].score
        );
    }

    /// @notice Record a financed deal
    /// @param identityId The identity ID of the financier
    /// @param volume The financed volume in USDC
    function recordFinancedDeal(uint256 identityId, uint256 volume) external {
        require(_authorizedTemplates[msg.sender], "Reputation: caller not authorized");
        require(identityId != 0, "Reputation: identityId is zero");

        _reputation[identityId].financedDeals++;
        _reputation[identityId].totalVolume += volume;
        _reputation[identityId].score = _calculateScore(_reputation[identityId]);

        emit ReputationUpdated(
            identityId,
            _reputation[identityId].completedDeals,
            _reputation[identityId].disputedDeals,
            _reputation[identityId].financedDeals,
            _reputation[identityId].totalVolume,
            _reputation[identityId].score
        );
    }

    /// @notice Get reputation data for an identity
    /// @param identityId The identity ID to query
    /// @return data The reputation data struct
    function getReputation(uint256 identityId) external view returns (ReputationData memory data) {
        return _reputation[identityId];
    }

    /// @notice Check if a caller is an authorized template
    /// @param template The address to check
    /// @return isAuthorized True if the template is authorized
    function isAuthorizedTemplate(address template) external view returns (bool isAuthorized) {
        return _authorizedTemplates[template];
    }

    /// @notice Authorize a template contract
    /// @dev Only callable by registry
    /// @param template The address of the template contract
    function authorizeTemplate(address template) external {
        require(msg.sender == REGISTRY, "Reputation: only registry can authorize");
        require(template != address(0), "Reputation: template is zero address");
        require(!_authorizedTemplates[template], "Reputation: template already authorized");

        _authorizedTemplates[template] = true;
        emit TemplateAuthorized(template);
    }

    /// @notice Revoke template authorization
    /// @dev Only callable by registry
    /// @param template The address of the template contract
    function revokeTemplate(address template) external {
        require(msg.sender == REGISTRY, "Reputation: only registry can revoke");
        require(_authorizedTemplates[template], "Reputation: template not authorized");

        _authorizedTemplates[template] = false;
        emit TemplateRevoked(template);
    }

    /// @notice Calculate reputation score
    /// @dev Score = (completed * 10 - disputed * 30)
    /// @param data The reputation data
    /// @return score The calculated score
    function _calculateScore(ReputationData memory data) private pure returns (uint256 score) {
        uint256 completedScore = data.completedDeals * 10;
        uint256 disputePenalty = data.disputedDeals * 30;
        
        if (completedScore <= disputePenalty) {
            return 0;
        }
        
        return (completedScore - disputePenalty);
    }
}
