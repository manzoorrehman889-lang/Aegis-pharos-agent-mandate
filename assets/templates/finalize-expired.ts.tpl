// Guardian or recovery: sweep USDC after mandate expiry
import { createWalletClient, http } from "viem";
import { privateKeyToAccount } from "viem/accounts";

const RPC = process.env.RPC!;
const MANDATE = process.env.MANDATE as `0x${string}`;
const TREASURY = process.env.TREASURY_ADDRESS as `0x${string}`;
const guardian = privateKeyToAccount(process.env.GUARDIAN_PRIVATE_KEY as `0x${string}`);

const client = createWalletClient({ account: guardian, transport: http(RPC) });

await client.writeContract({
  address: MANDATE,
  abi: [{
    name: "finalizeExpiredMandate",
    type: "function",
    inputs: [{ name: "to", type: "address" }],
  }] as const,
  functionName: "finalizeExpiredMandate",
  args: [TREASURY],
});
