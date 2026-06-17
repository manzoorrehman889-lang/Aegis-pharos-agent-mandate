#!/usr/bin/env npx tsx
/**
 * Judge demo — prints deployed addresses, policy state, remaining budget, explorer links.
 * Usage:
 *   npm run demo           # status dashboard
 *   npm run demo -- --run  # broadcast happy-path via forge (requires forge in PATH)
 *   DEPLOY=1 npm run demo -- --run  # deploy fresh stack first
 */
import { execSync } from "node:child_process";
import { resolve, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import type { Address, Hex } from "viem";
import {
  MANDATE,
  USDC,
  GATE,
  auditMandate,
  printAuditDashboard,
  requireEnv,
  explorerTx,
  publicClient,
  pharosAtlantic,
  RPC,
} from "../lib/chain.js";
import { mandateAbi } from "../lib/abis.js";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const runMode = process.argv.includes("--run");

function forge(cmd: string) {
  const full = `forge ${cmd} --rpc-url ${RPC}`;
  console.log(`\n> ${full}\n`);
  execSync(full, { cwd: root, stdio: "inherit", env: process.env });
}

async function simulateDenials(mandateAddr: Address) {
  const client = publicClient();
  const agent = requireEnv("AGENT_ADDRESS") as Address;
  const vendor = requireEnv("DEMO_VENDOR") as Address;

  const probes: { label: string; args: [Address, bigint] }[] = [
    { label: "Exceeds per-tx limit (20 USDC)", args: [vendor, 20_000_000n] },
    { label: "Exceeds daily limit (8 USDC after prior spends)", args: [vendor, 8_000_000n] },
  ];

  console.log("\n=== Denial probes (simulation — no broadcast) ===\n");
  for (const p of probes) {
    try {
      await client.simulateContract({
        address: mandateAddr,
        abi: mandateAbi,
        functionName: "spend",
        args: p.args,
        account: agent,
        chain: pharosAtlantic,
      });
      console.log(`  ${p.label}: unexpected success`);
    } catch (e: unknown) {
      const msg = e instanceof Error ? e.message : String(e);
      const match = msg.match(/Denied_\("([^"]+)"\)/) ?? msg.match(/reason: ([^,\n]+)/);
      console.log(`  ${p.label}: ${match?.[1] ?? msg.slice(0, 120)}`);
    }
  }
  console.log("");
}

async function main() {
  if (runMode) {
    requireEnv("OWNER_PRIVATE_KEY");
    requireEnv("AGENT_PRIVATE_KEY");
    if (process.env.DEPLOY === "1") {
      forge(
        `script script/DeployDemoAtlantic.s.sol:DeployDemoAtlantic --broadcast --private-key ${process.env.OWNER_PRIVATE_KEY}`
      );
    }
    requireEnv("MANDATE");
    requireEnv("USDC_ADDRESS");
    requireEnv("AGENT_ADDRESS");
    requireEnv("DEMO_VENDOR");
    forge(
      `script script/RunDemoAtlantic.s.sol:RunDemoAtlantic --broadcast --private-key ${process.env.OWNER_PRIVATE_KEY}`
    );
    console.log("\nHappy-path script complete. Check broadcast/ for tx hashes or PharosScan.\n");
  }

  const mandateAddr = (MANDATE ?? requireEnv("MANDATE")) as Address;
  try {
    const audit = await auditMandate(mandateAddr);
    printAuditDashboard(mandateAddr, audit);
    if (runMode) {
      await simulateDenials(mandateAddr);
    }
  } catch (e: unknown) {
    const msg = e instanceof Error ? e.message : String(e);
    console.warn(`\nWARN: Could not reach RPC (${msg.slice(0, 120)}).`);
    console.warn("Showing static addresses only:\n");
    console.log(`  AgentMandate: ${mandateAddr}`);
    if (USDC) console.log(`  USDC: ${USDC}`);
    if (GATE) console.log(`  Gate: ${GATE}`);
  }

  console.log("Pre-recorded demo txs: examples/DEMO_RESULTS.md");
}

main().catch((err) => {
  console.error(err.message ?? err);
  process.exit(1);
});
