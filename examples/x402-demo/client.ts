#!/usr/bin/env npx tsx
/**
 * x402 guarded pay demo: fetch → 402 → parse invoice → mandate.spend → retry with proof.
 */
import { config as loadEnv } from "dotenv";
import type { Address } from "viem";
import { payViaMandate } from "./payViaMandate.js";

loadEnv();

const BASE = process.env.X402_DEMO_URL ?? "http://127.0.0.1:3402";

type Invoice = {
  payTo: Address;
  amount: string;
  asset: string;
};

async function fetchWithGuardedPay(url: string): Promise<Response> {
  let res = await fetch(url);

  if (res.status !== 402) {
    if (res.ok) return res;
    throw new Error(`Unexpected status ${res.status}`);
  }

  const body = (await res.json()) as { invoice: Invoice };
  const { payTo, amount } = body.invoice;
  console.log("\n=== HTTP 402 — payment required ===");
  console.log(`  payTo:  ${payTo}`);
  console.log(`  amount: ${amount} ${body.invoice.asset}`);

  console.log("\n=== Paying via AgentMandate.spend() ===");
  const { hash, explorerUrl, receipt } = await payViaMandate(payTo, amount);
  console.log(`  tx hash: ${hash}`);
  console.log(`  explorer: ${explorerUrl}`);
  console.log(`  status: ${receipt.status}`);

  console.log("\n=== Retrying with X-Payment-Proof ===");
  res = await fetch(url, {
    headers: { "X-Payment-Proof": hash },
  });
  return res;
}

async function main() {
  const url = `${BASE}/paid-resource`;
  console.log(`GET ${url}`);
  const res = await fetchWithGuardedPay(url);
  const data = await res.json();
  console.log("\n=== Final response ===");
  console.log(JSON.stringify(data, null, 2));
  if (!res.ok) process.exit(1);
}

main().catch((e) => {
  console.error(e.message ?? e);
  process.exit(1);
});
