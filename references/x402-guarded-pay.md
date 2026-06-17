# x402 Guarded Pay Operation Instructions

> **Network**: Atlantic testnet · `assets/networks.json` → `atlantic.rpcUrl`  
> **Private key**: Agent spends use `$AGENT_PRIVATE_KEY` — **never** raw owner wallet for 402 payments

---

## Environment

**Bash / Git Bash / WSL**

```bash
export RPC=https://atlantic.dplabs-internal.com
export MANDATE=0x8E5F17Ff345921A751774EeF393452A13699f2fc
export GATE=0x4641Db9B566E8424A4D47553De9DbC3795abA5eb
export USDC=0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb

export AGENT_PRIVATE_KEY=0x...
export AGENT=$(cast wallet address --private-key $AGENT_PRIVATE_KEY)

export VENDOR=0x70997970C51812dc3A010C7d01b50e0d17dc79C8
export PAY_TO=0x...   # set per invoice after parsing 402 response body
```

**PowerShell**

```powershell
$env:RPC = "https://atlantic.dplabs-internal.com"
$env:MANDATE = "0x8E5F17Ff345921A751774EeF393452A13699f2fc"
$env:GATE = "0x4641Db9B566E8424A4D47553De9DbC3795abA5eb"
$env:USDC = "0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb"

$env:AGENT_PRIVATE_KEY = "0x..."
$env:AGENT = cast wallet address --private-key $env:AGENT_PRIVATE_KEY

$env:VENDOR = "0x70997970C51812dc3A010C7d01b50e0d17dc79C8"
$env:PAY_TO = "0x..."
```

> **Agent runtime:** This runbook uses **`$AGENT_PRIVATE_KEY` only**. Never load `$OWNER_PRIVATE_KEY` in the agent environment. Allowlisting is an **owner operation** — see `references/set-mandate.md#allowlist`.

**`$VENDOR` vs `$PAY_TO`:** `$VENDOR` is a fixed allowlisted payee you configure ahead of time. **`$PAY_TO` is dynamic** — each x402 invoice may specify a different recipient. Owner must `setAllowedTarget($PAY_TO, true)` **before** the agent can pay that invoice (or immediately when a new payTo appears).

### USDC amounts (6 decimals)

`spend()` requires **raw USDC** (`uint256`). x402 invoices often show **human** amounts (e.g. `8.0` USDC).

| Human (invoice) | Raw for `spend()` | Conversion |
|-----------------|-------------------|------------|
| 8 USDC | `8_000_000` | `human × 1_000_000` |
| 0.5 USDC | `500_000` | use `parseUnits("0.5", 6)` in TS |

**Shell (cross-platform via node):** `node -e "console.log(Math.round(8.5 * 1e6))"` · **TypeScript:** `parseUnits(amountHuman, 6)` from viem

Never pass human floats directly to `spend()` — always convert to raw 6-decimal units first.

---

## Overview

When an AI agent hits HTTP **402 Payment Required**, payment must route through **`AgentMandate.spend(payTo, amount)`** — not a raw USDC transfer. This enforces per-tx max, 24-hour spend window limit, allowlist, expiry, and kill-switch on-chain.

Runnable demo: [`examples/x402-demo/`](../examples/x402-demo/).

Flow: detect 402 → parse `payTo` + amount → pre-check policy → `spend()` → retry request with payment proof.

---

## Prerequisites

Pinned versions (tested in this repo — see `package.json`):

```bash
npm install @x402/fetch@^0.1.0 viem@^2.21.0 dotenv@^16.4.5 typescript@^5.4.5
```

Node templates load `MANDATE` from `.env` via `dotenv` — same value as shell `$MANDATE`.

**Owner allowlist (human admin — not agent):** Before the agent can pay a dynamic `payTo`, the owner must run `setAllowedTarget($PAY_TO, true)` on `$MANDATE`. See `references/set-mandate.md#allowlist`. The agent verifies allowlist on-chain and **aborts with an alert** if missing — it must never sign owner transactions.

Agent pre-check (abort if not allowlisted):

```bash
cast call $MANDATE "allowedTarget(address)(bool)" $PAY_TO --rpc-url $RPC
# must return true — if false:
node -e "console.error('ALERT: Dynamic payee not allowlisted. Owner action required: setAllowedTarget on MANDATE.'); process.exit(1)"
```

If `requireKyc=true`, owner must also allow on `$GATE` — see `references/set-mandate.md#kyc`.

---

## Policy pre-checks (before spend)

Run these with **`$PAY_TO`** and **`amount_raw`** from the invoice (after USDC conversion):

```bash
# human_usdc = 8.5 (or 0.5) — node handles decimals
export AMOUNT_RAW=$(node -e "console.log(Math.round(8.5 * 1e6))")

cast call $MANDATE "remainingToday()(uint256)" --rpc-url $RPC
# remainingToday >= AMOUNT_RAW

cast call $MANDATE "mandate()(address,uint256,uint256,uint64,bool)" --rpc-url $RPC
# perTxMax (field 1) >= AMOUNT_RAW; EXPIRY_UNIX or node time check <= expiry (field 3)

cast call $MANDATE "allowedTarget(address)(bool)" $PAY_TO --rpc-url $RPC
# must be true

cast call $MANDATE "frozen()(bool)" --rpc-url $RPC
cast call $MANDATE "finalized()(bool)" --rpc-url $RPC
# frozen == false; finalized == false
```

Full pre-spend reference: `references/agent-spend.md` (Pre-spend checks section).

---

## Guarded pay implementation

Source template: `assets/templates/x402-autopay-guarded.ts.tpl`. Critical sections below — copy into your agent project and wire to your x402 facilitator.

### Core: `spend()` via agent session key

```typescript
import { createPublicClient, createWalletClient, http, parseUnits } from "viem";
import { privateKeyToAccount } from "viem/accounts";

const RPC = process.env.RPC!;
const MANDATE = process.env.MANDATE as `0x${string}`;
const agent = privateKeyToAccount(process.env.AGENT_PRIVATE_KEY as `0x${string}`);

const publicClient = createPublicClient({ transport: http(RPC) });
const client = createWalletClient({ account: agent, transport: http(RPC) });

const mandateAbi = [
  {
    name: "allowedTarget",
    type: "function",
    stateMutability: "view",
    inputs: [{ name: "", type: "address" }],
    outputs: [{ name: "", type: "bool" }],
  },
  {
    name: "finalized",
    type: "function",
    stateMutability: "view",
    inputs: [],
    outputs: [{ name: "", type: "bool" }],
  },
  {
    name: "spend",
    type: "function",
    stateMutability: "nonpayable",
    inputs: [
      { name: "target", type: "address" },
      { name: "value", type: "uint256" },
    ],
    outputs: [],
  },
] as const;

/** @param amountUsdc human-readable USDC string e.g. "8" or "0.5" */
export async function payViaMandate(payTo: `0x${string}`, amountUsdc: string) {
  const isFinalized = await publicClient.readContract({
    address: MANDATE,
    abi: mandateAbi,
    functionName: "finalized",
  });
  if (isFinalized) {
    throw new Error("Execution halted: mandate is finalized. No further spends allowed.");
  }

  const isAllowed = await publicClient.readContract({
    address: MANDATE,
    abi: mandateAbi,
    functionName: "allowedTarget",
    args: [payTo],
  });
  if (!isAllowed) {
    throw new Error(`Dynamic payee ${payTo} is not allowed on the mandate. Requesting owner intervention.`);
  }

  const amount = parseUnits(amountUsdc, 6); // raw USDC for spend()
  return client.writeContract({
    address: MANDATE,
    abi: mandateAbi,
    functionName: "spend",
    args: [payTo, amount],
  });
}
```

### 402 detect → pay → retry loop

```typescript
// Pseudotype for invoice fields — match your x402 facilitator / 402 body schema
type X402Invoice = { payTo: `0x${string}`; amount: string }; // amount in human USDC

async function fetchWithGuardedPay(url: string, init?: RequestInit): Promise<Response> {
  let res = await fetch(url, init);

  if (res.status !== 402) return res;

  const invoice: X402Invoice = await res.json(); // parse payTo + amount from 402 body
  // payViaMandate checks allowedTarget on-chain before spend; aborts if not allowlisted

  const txHash = await payViaMandate(invoice.payTo, invoice.amount);
  console.log("mandate spend tx:", txHash);

  // Retry original request — attach payment proof per @x402/fetch / facilitator docs
  res = await fetch(url, {
    ...init,
    headers: {
      ...init?.headers,
      // "X-Payment": encodeProof(txHash, invoice)  — facilitator-specific
    },
  });
  return res;
}
```

**Customize:** proof header format, facilitator URL, and 402 JSON schema depend on the x402 server — keep `payViaMandate()` as the only on-chain payment path.

### Shell equivalent (no Node)

```bash
# After parsing payTo + human amount from 402 body:
export PAY_TO=0x...
export AMOUNT_RAW=$(node -e "console.log(Math.round(8.5 * 1e6))")

cast send $MANDATE "spend(address,uint256)" $PAY_TO $AMOUNT_RAW \
  --private-key $AGENT_PRIVATE_KEY --rpc-url $RPC
```

---

## Post-payment verification

After `spend()` succeeds, confirm on-chain before retrying the HTTP request:

```bash
# Budget remaining (raw — divide by 1e6)
cast call $MANDATE "remainingToday()(uint256)" --rpc-url $RPC

# Executed event audit (topic0)
cast logs --rpc-url $RPC --address $MANDATE --from-block 0 \
  "Executed(address,address,uint256,bytes)"

cast logs --rpc-url $RPC --address $MANDATE --from-block 0 \
  0xa1dc87642580cbea25e2fe763fc2c9b89e791e9385f216a20ceb3fcb033e267d
```

Explorer: `https://atlantic.pharosscan.xyz/tx/<transactionHash>`

If the HTTP retry still fails after a confirmed `Executed` event, the issue is **proof encoding** — not mandate policy.

---

## Error handling

### Mandate / policy (on-chain revert)

| Error | Cause | Fix |
|-------|-------|-----|
| `Exceeds daily limit` | Invoice exceeds 24-hour spend window | Lower usage or owner raises `dailyCap` |
| `Exceeds per-tx limit` | Invoice > `perTxMax` | Owner raises cap via `setMandate` or split requests |
| `Target not allowed` | `payTo` not on mandate allowlist | Alert owner — agent cannot fix; owner runs `setAllowedTarget($PAY_TO, true)` |
| `Frozen` | Kill-switch active | Owner: `unfreeze()` |
| `Counterparty not KYC'd` | `requireKyc` and gate miss | Owner: `setAllowed($PAY_TO, true)` on `$GATE` |

### x402-specific (off-chain / workflow)

| Error | Cause | Fix |
|-------|-------|-----|
| 402 invoice amount > `perTxMax` | Service charges more than policy | Owner raises `perTxMax` or agent rejects invoice |
| `payTo` changed between invoice and retry | Service rotates payment addresses | Re-allowlist new `$PAY_TO`; treat as new vendor |
| Payment proof rejected by server | On-chain tx OK but malformed proof | Verify `Executed` log exists; fix proof header encoding |
| Amount denomination mismatch | Invoice not in human USDC | Convert with `parseUnits(..., 6)` before `spend()` |
| HTTP retry still 402 after spend | Proof not attached or wrong facilitator | Log tx hash; debug x402 proof format |

> **Agent guidelines**
> 1. Never pay 402 invoices with a raw wallet transfer — always `mandate.spend(payTo, rawAmount)`
> 2. **Never load `$OWNER_PRIVATE_KEY` in agent runtime** — allowlisting is owner-only (`set-mandate.md#allowlist`)
> 3. Convert invoice amount to **raw USDC** before spend
> 4. Run pre-checks with **`$PAY_TO`** from the invoice (not a stale `$VENDOR`)
> 5. On revert: failed tx on pharosscan + reason from table above
> 6. On success: `remainingToday()` + `Executed` logs (`--from-block 0`) + explorer link, then retry HTTP
