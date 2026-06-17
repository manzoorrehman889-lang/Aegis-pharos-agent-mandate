import { createPublicClient, createWalletClient, http, parseUnits, type Address, type Hex } from "viem";
import { privateKeyToAccount } from "viem/accounts";
import { mandateAbi } from "../../lib/abis.js";
import { RPC, requireEnv, explorerTx, pharosAtlantic } from "../../lib/chain.js";

export async function payViaMandate(payTo: Address, amountUsdc: string) {
  const mandate = requireEnv("MANDATE") as Address;
  const agent = privateKeyToAccount(requireEnv("AGENT_PRIVATE_KEY") as Hex);

  const publicClient = createPublicClient({ chain: pharosAtlantic, transport: http(RPC) });
  const walletClient = createWalletClient({
    account: agent,
    chain: pharosAtlantic,
    transport: http(RPC),
  });

  const isFinalized = await publicClient.readContract({
    address: mandate,
    abi: mandateAbi,
    functionName: "finalized",
  });
  if (isFinalized) {
    throw new Error("Execution halted: mandate is finalized.");
  }

  const isAllowed = await publicClient.readContract({
    address: mandate,
    abi: mandateAbi,
    functionName: "allowedTarget",
    args: [payTo],
  });
  if (!isAllowed) {
    throw new Error(`Payee ${payTo} is not allowlisted. Owner must call setAllowedTarget.`);
  }

  const amount = parseUnits(amountUsdc, 6);
  const hash = await walletClient.writeContract({
    address: mandate,
    abi: mandateAbi,
    functionName: "spend",
    args: [payTo, amount],
  });

  const receipt = await publicClient.waitForTransactionReceipt({ hash });
  return { hash, receipt, explorerUrl: explorerTx(hash) };
}
