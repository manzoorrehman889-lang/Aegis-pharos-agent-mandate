// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {AgentMandate} from "../src/AgentMandate.sol";
import {ComplianceGate} from "../src/ComplianceGate.sol";
import {MockUSDC} from "./MockUSDC.sol";

contract AgentMandateTest is Test {
    AgentMandate mandate;
    ComplianceGate gate;
    MockUSDC usdc;

    address owner = makeAddr("owner");
    address agent = makeAddr("agent");
    address guardian = makeAddr("guardian");
    address recovery = makeAddr("recovery");
    address vendor = makeAddr("vendor");
    address stranger = makeAddr("stranger");
    address treasury = makeAddr("treasury");

    uint256 constant PER_TX = 10e6;
    uint256 constant DAILY = 25e6;
    uint64 expiry;

    function setUp() public {
        usdc = new MockUSDC();
        vm.startPrank(owner);
        gate = new ComplianceGate();
        mandate = new AgentMandate(address(usdc), address(gate), guardian, recovery);
        expiry = uint64(block.timestamp + 7 days);
        mandate.setMandate(agent, PER_TX, DAILY, expiry, false);
        mandate.setAllowedTarget(vendor, true);
        vm.stopPrank();

        usdc.mint(owner, 1_000e6);
        vm.startPrank(owner);
        usdc.approve(address(mandate), type(uint256).max);
        mandate.deposit(100e6);
        vm.stopPrank();
    }

    function test_spend_happyPath() public {
        vm.prank(agent);
        mandate.spend(vendor, 8e6);
        assertEq(usdc.balanceOf(vendor), 8e6);
        assertEq(mandate.remainingToday(), 17e6);
    }

    function test_spend_denied_notAgentKey() public {
        vm.prank(stranger);
        vm.expectRevert(abi.encodeWithSelector(AgentMandate.Denied_.selector, "Not agent key"));
        mandate.spend(vendor, 1e6);
    }

    function test_spend_denied_frozen() public {
        vm.prank(guardian);
        mandate.freeze();
        vm.prank(agent);
        vm.expectRevert(abi.encodeWithSelector(AgentMandate.Denied_.selector, "Frozen"));
        mandate.spend(vendor, 1e6);
    }

    function test_spend_denied_expired() public {
        vm.warp(expiry + 1);
        vm.prank(agent);
        vm.expectRevert(abi.encodeWithSelector(AgentMandate.Denied_.selector, "Mandate expired"));
        mandate.spend(vendor, 1e6);
    }

    function test_spend_denied_targetNotAllowed() public {
        vm.prank(agent);
        vm.expectRevert(abi.encodeWithSelector(AgentMandate.Denied_.selector, "Target not allowed"));
        mandate.spend(stranger, 1e6);
    }

    function test_spend_denied_exceedsPerTx() public {
        vm.prank(agent);
        vm.expectRevert(abi.encodeWithSelector(AgentMandate.Denied_.selector, "Exceeds per-tx limit"));
        mandate.spend(vendor, 11e6);
    }

    function test_spend_denied_exceedsDaily() public {
        vm.startPrank(agent);
        mandate.spend(vendor, 8e6);
        mandate.spend(vendor, 10e6);
        vm.expectRevert(abi.encodeWithSelector(AgentMandate.Denied_.selector, "Exceeds daily limit"));
        mandate.spend(vendor, 8e6);
        vm.stopPrank();
    }

    function test_dailyWindow_resetsAfter24h() public {
        vm.startPrank(agent);
        mandate.spend(vendor, 8e6);
        vm.warp(block.timestamp + 1 days);
        mandate.spend(vendor, 8e6);
        vm.stopPrank();
        assertEq(mandate.remainingToday(), 17e6);
    }

    function test_spend_denied_kycRequired() public {
        vm.prank(owner);
        mandate.setMandate(agent, PER_TX, DAILY, expiry, true);
        vm.prank(agent);
        vm.expectRevert(abi.encodeWithSelector(AgentMandate.Denied_.selector, "Counterparty not KYC'd"));
        mandate.spend(vendor, 1e6);
    }

    function test_guardianCanFreeze_notWithdraw() public {
        vm.prank(guardian);
        mandate.freeze();
        vm.prank(guardian);
        vm.expectRevert("Not owner");
        mandate.withdraw(treasury, 1e6);
    }

    function test_ownerWithdraw() public {
        vm.prank(owner);
        mandate.withdraw(treasury, 50e6);
        assertEq(usdc.balanceOf(treasury), 50e6);
    }

    function test_remainingToday() public {
        vm.prank(agent);
        mandate.spend(vendor, 8e6);
        assertEq(mandate.remainingToday(), 17e6);
    }

    function test_deposit_increasesBalance() public {
        usdc.mint(owner, 10e6);
        vm.startPrank(owner);
        mandate.deposit(10e6);
        vm.stopPrank();
        assertEq(usdc.balanceOf(address(mandate)), 110e6);
    }

    function test_setMandate_rejectsZeroAgent() public {
        vm.prank(owner);
        vm.expectRevert("Invalid agent key");
        mandate.setMandate(address(0), PER_TX, DAILY, expiry, false);
    }

    function test_setMandate_rejectsPastExpiry() public {
        vm.prank(owner);
        vm.expectRevert("Expiry must be in future");
        mandate.setMandate(agent, PER_TX, DAILY, uint64(block.timestamp), false);
    }

    function test_setMandate_rejectsPerTxAboveDaily() public {
        vm.prank(owner);
        vm.expectRevert("dailyCap must be >= perTxMax");
        mandate.setMandate(agent, DAILY + 1, DAILY, expiry, false);
    }

    function test_setMandate_rejectsKycWithoutGate() public {
        AgentMandate noGate =
            new AgentMandate(address(usdc), address(0), guardian, recovery);
        vm.expectRevert("KYC gate required");
        noGate.setMandate(agent, PER_TX, DAILY, expiry, true);
    }

    function test_setAllowedTarget_rejectsZeroAddress() public {
        vm.prank(owner);
        vm.expectRevert("Invalid target");
        mandate.setAllowedTarget(address(0), true);
    }

    function test_withdraw_rejectsZeroRecipient() public {
        vm.prank(owner);
        vm.expectRevert("Invalid recipient");
        mandate.withdraw(address(0), 1e6);
    }

    function test_spend_rejectsZeroTarget() public {
        vm.prank(agent);
        vm.expectRevert(abi.encodeWithSelector(AgentMandate.Denied_.selector, "Invalid target"));
        mandate.spend(address(0), 1e6);
    }

    function test_spend_rejectsZeroValue() public {
        vm.prank(agent);
        vm.expectRevert(abi.encodeWithSelector(AgentMandate.Denied_.selector, "Zero value"));
        mandate.spend(vendor, 0);
    }

    function test_spend_succeedsWithKyc() public {
        vm.prank(owner);
        gate.setAllowed(vendor, true);
        vm.prank(owner);
        mandate.setMandate(agent, PER_TX, DAILY, expiry, true);
        vm.prank(agent);
        mandate.spend(vendor, 5e6);
        assertEq(usdc.balanceOf(vendor), 5e6);
    }

    function test_constructor_rejectsZeroToken() public {
        vm.expectRevert("Invalid token");
        new AgentMandate(address(0), address(gate), guardian, recovery);
    }

    function test_finalizeExpired_ownerSucceeds() public {
        vm.warp(expiry + 1);
        vm.prank(owner);
        mandate.finalizeExpiredMandate(treasury);
        assertEq(usdc.balanceOf(treasury), 100e6);
        assertTrue(mandate.finalized());
    }

    function test_finalizeExpired_guardianSucceeds() public {
        vm.warp(expiry + 1);
        vm.prank(guardian);
        mandate.finalizeExpiredMandate(treasury);
        assertEq(usdc.balanceOf(treasury), 100e6);
    }

    function test_finalizeExpired_recoverySucceeds() public {
        vm.warp(expiry + 1);
        vm.prank(recovery);
        mandate.finalizeExpiredMandate(treasury);
        assertEq(usdc.balanceOf(treasury), 100e6);
    }

    function test_finalizeExpired_deniedBeforeExpiry() public {
        vm.prank(guardian);
        vm.expectRevert("Mandate not expired");
        mandate.finalizeExpiredMandate(treasury);
    }

    function test_finalizeExpired_deniedUnauthorized() public {
        vm.warp(expiry + 1);
        vm.prank(stranger);
        vm.expectRevert("Not authorized");
        mandate.finalizeExpiredMandate(treasury);
    }

    function test_finalizeExpired_deniedTwice() public {
        vm.warp(expiry + 1);
        vm.prank(owner);
        mandate.finalizeExpiredMandate(treasury);
        vm.prank(owner);
        vm.expectRevert("Already finalized");
        mandate.finalizeExpiredMandate(treasury);
    }

    function test_spend_denied_afterFinalized() public {
        vm.warp(expiry + 1);
        vm.prank(recovery);
        mandate.finalizeExpiredMandate(treasury);
        vm.prank(agent);
        vm.expectRevert(abi.encodeWithSelector(AgentMandate.Denied_.selector, "Finalized"));
        mandate.spend(vendor, 1e6);
    }
}
