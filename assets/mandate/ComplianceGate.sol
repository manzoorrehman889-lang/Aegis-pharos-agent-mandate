// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @title ComplianceGate
/// @notice Allowlist counterparty checker; drop-in for zk-KYC via isAllowed interface.
contract ComplianceGate is Ownable {
    mapping(address => bool) public allowed;

    event AllowedUpdated(address indexed account, bool status);

    constructor() Ownable(msg.sender) {}

    function isAllowed(address account) external view returns (bool) {
        return allowed[account];
    }

    function setAllowed(address account, bool status) external onlyOwner {
        allowed[account] = status;
        emit AllowedUpdated(account, status);
    }

    function setAllowedBatch(address[] calldata accounts, bool status) external onlyOwner {
        uint256 len = accounts.length;
        for (uint256 i; i < len; ++i) {
            allowed[accounts[i]] = status;
            emit AllowedUpdated(accounts[i], status);
        }
    }
}
