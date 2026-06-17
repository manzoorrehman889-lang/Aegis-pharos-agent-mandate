// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console} from "forge-std/Script.sol";
import {ComplianceGate} from "../src/ComplianceGate.sol";
import {AgentMandate} from "../src/AgentMandate.sol";

contract DeployAgentMandate is Script {
    function run() external {
        address usdc = vm.envAddress("USDC_ADDRESS");
        address guardian = vm.envOr("GUARDIAN_ADDRESS", address(0));
        address recovery = vm.envOr("RECOVERY_ADDRESS", address(0));

        vm.startBroadcast();

        ComplianceGate gate = new ComplianceGate();
        AgentMandate mandate = new AgentMandate(usdc, address(gate), guardian, recovery);

        vm.stopBroadcast();

        console.log("=== Deploy Result ===");
        console.log("ComplianceGate:", address(gate));
        console.log("AgentMandate:", address(mandate));
        console.log("Owner:", mandate.owner());
        console.log("Token (USDC):", address(mandate.token()));
        console.log("Guardian:", mandate.guardian());
        console.log("Recovery:", mandate.recovery());
    }
}
