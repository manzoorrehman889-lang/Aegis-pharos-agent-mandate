# Agent Overspend Blocked (Hero Demo)

The demo moment: agent stopped by on-chain policy, not trust.

**Live mandate:** `0x8E5F17Ff345921A751774EeF393452A13699f2fc` — see [DEMO_RESULTS.md](../DEMO_RESULTS.md).

## Setup

Policy configured: **10 USDC/tx**, **25 USDC** per 24-hour spend window. Vendor allowlisted. **100 USDC** deposited (demo MockUSDC).

## Sequence (24-hour window — live-proven)

| Step | Action | Expected | Live tx |
|------|--------|----------|---------|
| 1 | Agent `spend(vendor, 8 USDC)` | Success — `Executed` | [tx](https://atlantic.pharosscan.xyz/tx/0x5e81951f1fec0abf17b4787e080f29e2cc9214ac3f6af7e1a4ec26c7b4d61b8b) |
| 2 | Agent `spend(vendor, 10 USDC)` | Success — 18 USDC in window | [tx](https://atlantic.pharosscan.xyz/tx/0x563f889d20a2b04eabf9c27ba678c470c1a355019ec2ed38cfd0d5037f89c753) |
| 3 | Agent `spend(vendor, 8 USDC)` | **REVERT** `"Exceeds daily limit"` (26 > 25) | [tx](https://atlantic.pharosscan.xyz/tx/0x326d9c047b31c8767fabe16282abe7adfda2864792edcaccd5e7bdffcc884a1c) |

## Other denials (also live)

| Step | Action | Expected | Live tx |
|------|--------|----------|---------|
| — | Agent `spend(vendor, 20 USDC)` | **REVERT** `"Exceeds per-tx limit"` | [tx](https://atlantic.pharosscan.xyz/tx/0x07e53c62f3b54349892e324cce09efd0d575313031fa2f5ffce2bd536cdd6174) |
| — | Owner `freeze()` then agent spend | **REVERT** `"Frozen"` | [freeze](https://atlantic.pharosscan.xyz/tx/0x95f434e55363092f6d031f527f1c9ff25ef205d593c75f77acc9a71b039c90d1) · [denial](https://atlantic.pharosscan.xyz/tx/0xb86b76fc985bd7fbb100d323c5a5c9df7bb90ae8b5abf25dc50d109d07f2fa56) |

## Commands

```bash
# 24-hour window demo — agent key (use --gas-limit for denial txs)
cast send $MANDATE "spend(address,uint256)" $VENDOR 8000000 \
  --private-key $AGENT_PRIVATE_KEY --rpc-url $RPC

cast send $MANDATE "spend(address,uint256)" $VENDOR 10000000 \
  --private-key $AGENT_PRIVATE_KEY --rpc-url $RPC

# Third spend reverts: Exceeds daily limit
cast send $MANDATE "spend(address,uint256)" $VENDOR 8000000 \
  --private-key $AGENT_PRIVATE_KEY --rpc-url $RPC --gas-limit 250000
```

## What to Show Judges

1. Two successful spends then **`Exceeds daily limit`** on PharosScan — [denial tx](https://atlantic.pharosscan.xyz/tx/0x326d9c047b31c8767fabe16282abe7adfda2864792edcaccd5e7bdffcc884a1c)
2. `Executed` events on successful txs:

```bash
cast logs --rpc-url $RPC --address $MANDATE --from-block 0 \
  "Executed(address,address,uint256,bytes)"
```

Full demo trail: [examples/DEMO_RESULTS.md](../DEMO_RESULTS.md)
