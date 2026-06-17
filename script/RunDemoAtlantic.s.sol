// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console} from "forge-std/Script.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {AgentMandate} from "../src/AgentMandate.sol";

/// @dev Happy-path setup + successful spend (denials run separately via cast for on-chain revert links).
contract RunDemoAtlantic is Script {
    function run() external {
        address mandateAddr = vm.envAddress("MANDATE");
        address usdc = vm.envAddress("USDC_ADDRESS");
        address agent = vm.envAddress("AGENT_ADDRESS");
        address vendor = vm.envAddress("DEMO_VENDOR");
        uint64 expiry = uint64(vm.envOr("EXPIRY_UNIX", block.timestamp + 7 days));
        uint256 ownerPk = vm.envUint("OWNER_PRIVATE_KEY");
        uint256 agentPk = vm.envUint("AGENT_PRIVATE_KEY");

        AgentMandate mandate = AgentMandate(mandateAddr);

        vm.startBroadcast(ownerPk);
        IERC20(usdc).approve(mandateAddr, 100_000_000);
        mandate.deposit(100_000_000);
        mandate.setMandate(agent, 10_000_000, 25_000_000, expiry, false);
        mandate.setAllowedTarget(vendor, true);
        vm.stopBroadcast();

        vm.startBroadcast(agentPk);
        mandate.spend(vendor, 8_000_000);
        vm.stopBroadcast();

        console.log("Mandate:", mandateAddr);
        console.log("Executed spend: 8 USDC to vendor", vendor);
    }
}
