// Owner: configure mandate policy via viem
// Copy to scripts/set-mandate.ts and fill env vars

import { createWalletClient, http, parseUnits } from "viem";
import { privateKeyToAccount } from "viem/accounts";

const RPC = process.env.RPC!;
const MANDATE = process.env.MANDATE as `0x${string}`;
const owner = privateKeyToAccount(process.env.OWNER_PRIVATE_KEY as `0x${string}`);
const agent = process.env.AGENT_ADDRESS as `0x${string}`;

const client = createWalletClient({ account: owner, transport: http(RPC) });

const abi = [{
  name: "setMandate",
  type: "function",
  inputs: [
    { name: "agentKey", type: "address" },
    { name: "perTxMax", type: "uint256" },
    { name: "dailyCap", type: "uint256" },
    { name: "expiry", type: "uint64" },
    { name: "requireKyc", type: "bool" },
  ],
}] as const;

const expiry = BigInt(Math.floor(Date.now() / 1000) + 7 * 86400);

await client.writeContract({
  address: MANDATE,
  abi,
  functionName: "setMandate",
  args: [agent, parseUnits("10", 6), parseUnits("25", 6), expiry, true],
});
