# Guarded x402 Shopping

Agent pays a 402 paywall through the mandate — pay-per-call that respects policy.

## Prerequisites

- x402-enabled API endpoint on Pharos
- `@x402/fetch` installed
- x402 `payTo` address allowlisted on mandate

## Sequence

1. Owner allowlists x402 payment recipient:

```bash
cast send $MANDATE "setAllowedTarget(address,bool)" $PAY_TO true \
  --private-key $OWNER_PRIVATE_KEY --rpc-url $RPC
```

2. Agent fetches paid endpoint → receives HTTP 402
3. Agent calls `mandate.spend(payTo, amount)` via session key (see `assets/templates/x402-autopay-guarded.ts.tpl`)
4. Payment succeeds if within `perTxMax` and `remainingToday()`

## Denial Example

If invoice exceeds daily cap, on-chain revert `"Exceeds daily limit"` — same as manual spend demo.

## Reference

`references/x402-guarded-pay.md`
