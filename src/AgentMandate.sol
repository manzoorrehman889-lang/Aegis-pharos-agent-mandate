// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {SafeERC20, IERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

interface ICompliance {
    function isAllowed(address account) external view returns (bool);
}

/// @title AgentMandate
/// @notice Policy-governed smart account for AI agent USDC spending.
/// @dev dailyCap is the 24-hour spend window limit (resets on first spend after windowStart + 1 days).
contract AgentMandate is ReentrancyGuard {
    using SafeERC20 for IERC20;

    struct Mandate {
        address agentKey;
        uint256 perTxMax;
        uint256 dailyCap;
        uint64 expiry;
        bool requireKyc;
    }

    address public owner;
    address public guardian;
    address public recovery;
    IERC20 public token;
    ICompliance public gate;
    Mandate public mandate;
    bool public frozen;
    bool public finalized;

    uint256 public windowStart;
    uint256 public windowSpent;

    mapping(address => bool) public allowedTarget;

    event Executed(address indexed agent, address indexed target, uint256 value, bytes data);
    event MandateUpdated(address agentKey, uint256 perTxMax, uint256 dailyCap, uint64 expiry, bool requireKyc);
    event TargetAllowed(address indexed target, bool status);
    event Frozen(address indexed by);
    event Unfrozen(address indexed by);
    event Deposited(address indexed from, uint256 amount);
    event Withdrawn(address indexed to, uint256 amount);
    event RecoveryUpdated(address recovery);
    event MandateFinalized(address indexed to, uint256 amount, address indexed by);

    error Denied_(string reason);

    modifier onlyOwner() {
        require(msg.sender == owner, "Not owner");
        _;
    }

    constructor(address _token, address _gate, address _guardian, address _recovery) {
        require(_token != address(0), "Invalid token");
        owner = msg.sender;
        token = IERC20(_token);
        gate = ICompliance(_gate);
        guardian = _guardian;
        recovery = _recovery;
        windowStart = block.timestamp;
    }

    function setMandate(
        address agentKey,
        uint256 perTxMax,
        uint256 dailyCap,
        uint64 expiry,
        bool requireKyc
    ) external onlyOwner {
        require(agentKey != address(0), "Invalid agent key");
        require(expiry > block.timestamp, "Expiry must be in future");
        require(dailyCap >= perTxMax, "dailyCap must be >= perTxMax");
        if (requireKyc) {
            require(address(gate) != address(0), "KYC gate required");
        }
        mandate = Mandate(agentKey, perTxMax, dailyCap, expiry, requireKyc);
        emit MandateUpdated(agentKey, perTxMax, dailyCap, expiry, requireKyc);
    }

    function setAllowedTarget(address target, bool status) external onlyOwner {
        if (status) {
            require(target != address(0), "Invalid target");
        }
        allowedTarget[target] = status;
        emit TargetAllowed(target, status);
    }

    function setRecovery(address _recovery) external onlyOwner {
        recovery = _recovery;
        emit RecoveryUpdated(_recovery);
    }

    function deposit(uint256 amount) external {
        token.safeTransferFrom(msg.sender, address(this), amount);
        emit Deposited(msg.sender, amount);
    }

    function withdraw(address to, uint256 amount) external onlyOwner nonReentrant {
        require(to != address(0), "Invalid recipient");
        token.safeTransfer(to, amount);
        emit Withdrawn(to, amount);
    }

    function freeze() external {
        require(msg.sender == owner || msg.sender == guardian, "Not authorized");
        frozen = true;
        emit Frozen(msg.sender);
    }

    function unfreeze() external onlyOwner {
        frozen = false;
        emit Unfrozen(msg.sender);
    }

    function spend(address target, uint256 value) external nonReentrant {
        _check(target, value);
        windowSpent += value;
        token.safeTransfer(target, value);
        emit Executed(mandate.agentKey, target, value, "");
    }

    function finalizeExpiredMandate(address to) external nonReentrant {
        require(block.timestamp > mandate.expiry, "Mandate not expired");
        require(!finalized, "Already finalized");
        require(
            msg.sender == owner || msg.sender == guardian || msg.sender == recovery,
            "Not authorized"
        );
        require(to != address(0), "Invalid recipient");

        finalized = true;
        uint256 amount = token.balanceOf(address(this));
        if (amount > 0) {
            token.safeTransfer(to, amount);
        }
        emit MandateFinalized(to, amount, msg.sender);
    }

    /// @notice Remaining spend allowance in the current 24-hour spend window.
    function remainingToday() external view returns (uint256) {
        if (block.timestamp >= windowStart + 1 days) {
            return mandate.dailyCap;
        }
        return mandate.dailyCap > windowSpent ? mandate.dailyCap - windowSpent : 0;
    }

    function _check(address target, uint256 value) internal {
        if (msg.sender != mandate.agentKey) {
            revert Denied_("Not agent key");
        }
        if (frozen) {
            revert Denied_("Frozen");
        }
        if (finalized) {
            revert Denied_("Finalized");
        }
        if (block.timestamp > mandate.expiry) {
            revert Denied_("Mandate expired");
        }
        if (target == address(0)) {
            revert Denied_("Invalid target");
        }
        if (!allowedTarget[target]) {
            revert Denied_("Target not allowed");
        }
        if (value == 0) {
            revert Denied_("Zero value");
        }
        if (value > mandate.perTxMax) {
            revert Denied_("Exceeds per-tx limit");
        }

        if (block.timestamp >= windowStart + 1 days) {
            windowStart = block.timestamp;
            windowSpent = 0;
        }
        if (windowSpent + value > mandate.dailyCap) {
            revert Denied_("Exceeds daily limit");
        }

        if (mandate.requireKyc && !gate.isAllowed(target)) {
            revert Denied_("Counterparty not KYC'd");
        }
    }
}
