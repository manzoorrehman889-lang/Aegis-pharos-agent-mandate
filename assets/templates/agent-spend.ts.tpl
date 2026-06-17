// Agent: spend within mandate via viem (session key only)
import { createWalletClient, http, parseUnits } from "viem";
import { privateKeyToAccount } from "viem/accounts";

const RPC = process.env.RPC!;
const MANDATE = process.env.MANDATE as `0x${string}`;
const VENDOR = process.env.VENDOR_ADDRESS as `0x${string}`;
const agent = privateKeyToAccount(process.env.AGENT_PRIVATE_KEY as `0x${string}`);

const client = createWalletClient({ account: agent, transport: http(RPC) });

const abi = [{
  name: "spend",
  type: "function",
  inputs: [
    { name: "target", type: "address" },
    { name: "value", type: "uint256" },
  ],
}] as const;

await client.writeContract({
  address: MANDATE,
  abi,
  functionName: "spend",
  args: [VENDOR, parseUnits("8", 6)],
});
