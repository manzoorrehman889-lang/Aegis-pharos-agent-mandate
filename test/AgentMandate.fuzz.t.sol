// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {AgentMandate} from "../src/AgentMandate.sol";
import {ComplianceGate} from "../src/ComplianceGate.sol";
import {MockUSDC} from "./MockUSDC.sol";

contract AgentMandateFuzzTest is Test {
    AgentMandate mandate;
    ComplianceGate gate;
    MockUSDC usdc;

    address owner = makeAddr("owner");
    address agent = makeAddr("agent");
    address guardian = makeAddr("guardian");
    address recovery = makeAddr("recovery");
    address vendor = makeAddr("vendor");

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

    function testFuzz_spendWithinCaps(uint256 amount) public {
        amount = bound(amount, 1, PER_TX);
        uint256 remaining = mandate.remainingToday();
        if (amount > remaining) {
            vm.prank(agent);
            vm.expectRevert(abi.encodeWithSelector(AgentMandate.Denied_.selector, "Exceeds daily limit"));
            mandate.spend(vendor, amount);
            return;
        }
        uint256 before = usdc.balanceOf(vendor);
        vm.prank(agent);
        mandate.spend(vendor, amount);
        assertEq(usdc.balanceOf(vendor), before + amount);
        assertLe(mandate.windowSpent(), DAILY);
    }

    function testFuzz_nonAgentCannotSpend(address caller, uint256 amount) public {
        vm.assume(caller != agent);
        vm.assume(caller != address(0));
        amount = bound(amount, 1, PER_TX);
        vm.prank(caller);
        vm.expectRevert(abi.encodeWithSelector(AgentMandate.Denied_.selector, "Not agent key"));
        mandate.spend(vendor, amount);
    }
}
