// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {StdInvariant} from "forge-std/StdInvariant.sol";
import {AgentMandate} from "../src/AgentMandate.sol";
import {ComplianceGate} from "../src/ComplianceGate.sol";
import {MockUSDC} from "./MockUSDC.sol";

contract AgentMandateHandler is Test {
    AgentMandate public mandate;
    MockUSDC public usdc;
    ComplianceGate public gate;

    address public owner;
    address public agent;
    address public guardian;
    address public recovery;
    address public vendor;
    address public treasury;

    uint256 public successfulSpends;
    uint256 public lastWindowSpent;

    uint256 public constant PER_TX_MAX = 10e6;
    uint256 public constant DAILY_CAP = 25e6;

    constructor() {
        owner = makeAddr("owner");
        agent = makeAddr("agent");
        guardian = makeAddr("guardian");
        recovery = makeAddr("recovery");
        vendor = makeAddr("vendor");
        treasury = makeAddr("treasury");

        usdc = new MockUSDC();
        vm.startPrank(owner);
        gate = new ComplianceGate();
        mandate = new AgentMandate(address(usdc), address(gate), guardian, recovery);
        uint64 expiry = uint64(block.timestamp + 365 days);
        mandate.setMandate(agent, PER_TX_MAX, DAILY_CAP, expiry, false);
        mandate.setAllowedTarget(vendor, true);
        vm.stopPrank();

        usdc.mint(owner, 10_000e6);
        vm.startPrank(owner);
        usdc.approve(address(mandate), type(uint256).max);
        mandate.deposit(1_000e6);
        vm.stopPrank();
    }

    function spend(uint256 amount) external {
        amount = bound(amount, 1, PER_TX_MAX);
        vm.prank(agent);
        try mandate.spend(vendor, amount) {
            successfulSpends++;
            lastWindowSpent = mandate.windowSpent();
        } catch {}
    }

    function guardianWithdraw(uint256 amount) external {
        amount = bound(amount, 1, 1e6);
        vm.prank(guardian);
        try mandate.withdraw(treasury, amount) {} catch {}
    }

    function warpDay() external {
        vm.warp(block.timestamp + 1 days + 1);
    }

    function finalizeAfterExpiry() external {
        (, , , uint64 expiry,) = mandate.mandate();
        if (block.timestamp <= expiry) {
            vm.warp(expiry + 1);
        }
        vm.prank(recovery);
        try mandate.finalizeExpiredMandate(treasury) {} catch {}
    }
}

contract AgentMandateInvariantTest is StdInvariant, Test {
    AgentMandateHandler public handler;

    function setUp() public {
        handler = new AgentMandateHandler();
        targetContract(address(handler));
    }

    function invariant_windowSpentWithinDailyCap() public view {
        assertLe(handler.mandate().windowSpent(), handler.DAILY_CAP());
    }

    function invariant_guardianCannotWithdraw() public {
        uint256 treasuryBefore = handler.usdc().balanceOf(handler.treasury());
        handler.guardianWithdraw(1e6);
        assertEq(handler.usdc().balanceOf(handler.treasury()), treasuryBefore);
    }

    function invariant_allowlistedTargetOnly() public view {
        assertTrue(handler.mandate().allowedTarget(handler.vendor()));
    }

    function invariant_finalizedStopsSpending() public {
        if (!handler.mandate().finalized()) return;
        uint256 before = handler.successfulSpends();
        handler.spend(1e6);
        assertEq(handler.successfulSpends(), before);
    }
}
