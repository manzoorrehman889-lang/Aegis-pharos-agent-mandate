# x402 Guarded Pay Demo

Runnable end-to-end demo: HTTP 402 → parse invoice → `AgentMandate.spend()` → retry with payment proof.

## Prerequisites

```bash
cp .env.example .env
# MANDATE, AGENT_PRIVATE_KEY, DEMO_VENDOR (allowlisted payee), RPC
npm install
```

Ensure `DEMO_VENDOR` is allowlisted on the mandate (`setAllowedTarget`).

## Run

**Terminal 1 — mock 402 server:**

```bash
npm run demo:x402:server
```

**Terminal 2 — guarded pay client:**

```bash
npm run demo:x402
```

## Expected output

```
GET http://127.0.0.1:3402/paid-resource

=== HTTP 402 — payment required ===
  payTo:  0x7099...
  amount: 1.0 USDC

=== Paying via AgentMandate.spend() ===
  tx hash: 0x...
  explorer: https://atlantic.pharosscan.xyz/tx/0x...
  status: success

=== Retrying with X-Payment-Proof ===

=== Final response ===
{ "ok": true, "resource": "premium-data", "paymentProof": "0x..." }
```

## Notes

- Payment routes through `spend()` — same per-tx max, 24-hour spend window, allowlist, and freeze rules as manual spends.
- `@x402/fetch` can wrap this flow for production facilitators; this demo uses explicit 402 parsing for clarity.
- See [`references/x402-guarded-pay.md`](../../references/x402-guarded-pay.md) for Atlantic addresses and owner allowlist steps.
