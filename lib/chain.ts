import { config as loadEnv } from "dotenv";
import { readFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { createPublicClient, createWalletClient, http, type Address, type Chain, type Hex } from "viem";
import { privateKeyToAccount } from "viem/accounts";
import { mandateAbi } from "./abis.js";

loadEnv();

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");

export function loadNetworks() {
  const raw = readFileSync(resolve(root, "assets/networks.json"), "utf8");
  return JSON.parse(raw) as {
    atlantic: { rpcUrl: string; explorerUrl: string; chainId: number };
  };
}

export const RPC = process.env.RPC ?? loadNetworks().atlantic.rpcUrl;
export const EXPLORER =
  process.env.EXPLORER_URL ?? loadNetworks().atlantic.explorerUrl;

export const pharosAtlantic = {
  id: 688689,
  name: "Pharos Atlantic",
  nativeCurrency: { name: "PHRS", symbol: "PHRS", decimals: 18 },
  rpcUrls: { default: { http: [RPC] } },
} as const satisfies Chain;

export const MANDATE = process.env.MANDATE as Address | undefined;
export const GATE = process.env.COMPLIANCE_GATE_ADDRESS as Address | undefined;
export const USDC = process.env.USDC_ADDRESS as Address | undefined;

export function requireEnv(name: string): string {
  const v = process.env[name];
  if (!v) throw new Error(`Missing required env: ${name} (copy .env.example to .env)`);
  return v;
}

export function explorerAddress(addr: Address) {
  return `${EXPLORER}/address/${addr}`;
}

export function explorerTx(hash: Hex) {
  return `${EXPLORER}/tx/${hash}`;
}

export function formatUsdc(raw: bigint): string {
  const whole = raw / 1_000_000n;
  const frac = raw % 1_000_000n;
  if (frac === 0n) return `${whole} USDC`;
  return `${whole}.${frac.toString().padStart(6, "0").replace(/0+$/, "")} USDC`;
}

export function publicClient() {
  return createPublicClient({ chain: pharosAtlantic, transport: http(RPC) });
}

export function ownerWallet() {
  return createWalletClient({
    account: privateKeyToAccount(requireEnv("OWNER_PRIVATE_KEY") as Hex),
    chain: pharosAtlantic,
    transport: http(RPC),
  });
}

export function agentWallet() {
  return createWalletClient({
    account: privateKeyToAccount(requireEnv("AGENT_PRIVATE_KEY") as Hex),
    chain: pharosAtlantic,
    transport: http(RPC),
  });
}

export async function auditMandate(mandateAddr: Address) {
  const client = publicClient();
  const m = await client.readContract({
    address: mandateAddr,
    abi: mandateAbi,
    functionName: "mandate",
  });
  const remaining = await client.readContract({
    address: mandateAddr,
    abi: mandateAbi,
    functionName: "remainingToday",
  });
  const spent = await client.readContract({
    address: mandateAddr,
    abi: mandateAbi,
    functionName: "windowSpent",
  });
  const frozen = await client.readContract({
    address: mandateAddr,
    abi: mandateAbi,
    functionName: "frozen",
  });
  const finalized = await client.readContract({
    address: mandateAddr,
    abi: mandateAbi,
    functionName: "finalized",
  });
  let balance = 0n;
  if (USDC) {
    balance = await client.readContract({
      address: USDC,
      abi: [
        {
          name: "balanceOf",
          type: "function",
          stateMutability: "view",
          inputs: [{ name: "", type: "address" }],
          outputs: [{ name: "", type: "uint256" }],
        },
      ],
      functionName: "balanceOf",
      args: [mandateAddr],
    });
  }

  return {
    agentKey: m[0],
    perTxMax: m[1],
    dailyCap: m[2],
    expiry: m[3],
    requireKyc: m[4],
    remainingToday: remaining,
    windowSpent: spent,
    frozen,
    finalized,
    mandateBalance: balance,
  };
}

export function printAuditDashboard(mandateAddr: Address, audit: Awaited<ReturnType<typeof auditMandate>>) {
  console.log("\n=== Aegis Judge Demo — Policy Dashboard ===\n");
  console.log("Contracts:");
  console.log(`  AgentMandate: ${mandateAddr}`);
  console.log(`    ${explorerAddress(mandateAddr)}`);
  if (GATE) console.log(`  ComplianceGate: ${GATE}\n    ${explorerAddress(GATE)}`);
  if (USDC) console.log(`  USDC: ${USDC}\n    ${explorerAddress(USDC)}`);

  console.log("\nPolicy:");
  console.log(`  Agent key:     ${audit.agentKey}`);
  console.log(`  Per-tx max:    ${formatUsdc(audit.perTxMax)} (raw ${audit.perTxMax})`);
  console.log(`  24h window:    ${formatUsdc(audit.dailyCap)} (raw ${audit.dailyCap})`);
  console.log(`  Expiry:        ${audit.expiry} (${new Date(Number(audit.expiry) * 1000).toISOString()})`);
  console.log(`  Require KYC:   ${audit.requireKyc}`);

  console.log("\nState:");
  console.log(`  Mandate balance: ${formatUsdc(audit.mandateBalance)}`);
  console.log(`  Window spent:    ${formatUsdc(audit.windowSpent)}`);
  console.log(`  Remaining today: ${formatUsdc(audit.remainingToday)}`);
  console.log(`  Frozen:          ${audit.frozen}`);
  console.log(`  Finalized:       ${audit.finalized}`);
  console.log("");
}
