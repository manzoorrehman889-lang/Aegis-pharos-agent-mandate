// Owner or guardian: kill-switch
import { createWalletClient, http } from "viem";
import { privateKeyToAccount } from "viem/accounts";

const RPC = process.env.RPC!;
const MANDATE = process.env.MANDATE as `0x${string}`;
const owner = privateKeyToAccount(process.env.OWNER_PRIVATE_KEY as `0x${string}`);

const client = createWalletClient({ account: owner, transport: http(RPC) });

await client.writeContract({
  address: MANDATE,
  abi: [{ name: "freeze", type: "function", inputs: [] }] as const,
  functionName: "freeze",
});
