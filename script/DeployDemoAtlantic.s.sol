// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console} from "forge-std/Script.sol";
import {MockUSDC} from "../src/MockUSDC.sol";
import {ComplianceGate} from "../src/ComplianceGate.sol";
import {AgentMandate} from "../src/AgentMandate.sol";

/// @dev Deploy demo USDC + fresh mandate stack for Atlantic hackathon demo.
contract DeployDemoAtlantic is Script {
    uint256 internal constant MINT_AMOUNT = 100_000_000; // 100 USDC (6 decimals)

    function run() external {
        address guardian = vm.envOr("GUARDIAN_ADDRESS", address(0));
        address recovery = vm.envOr("RECOVERY_ADDRESS", address(0));

        vm.startBroadcast();

        MockUSDC usdc = new MockUSDC();
        usdc.mint(msg.sender, MINT_AMOUNT);

        ComplianceGate gate = new ComplianceGate();
        AgentMandate mandate = new AgentMandate(address(usdc), address(gate), guardian, recovery);

        vm.stopBroadcast();

        console.log("=== Atlantic Demo Deploy ===");
        console.log("MockUSDC (demo token):", address(usdc));
        console.log("ComplianceGate:", address(gate));
        console.log("AgentMandate:", address(mandate));
        console.log("Owner:", mandate.owner());
        console.log("Minted to owner (raw):", MINT_AMOUNT);
    }
}
