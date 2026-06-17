# Expired Mandate Recovery

Demonstrates `finalizeExpiredMandate` — funds never stranded when owner disappears.

## Setup

Deploy with `RECOVERY_ADDRESS` or `GUARDIAN_ADDRESS` set. Fund mandate. Set short expiry for demo (or warp in tests).

## Sequence

| Step | Action | Expected |
|------|--------|----------|
| 1 | Wait until `block.timestamp > mandate.expiry` | Agent cannot spend |
| 2 | Agent tries spend | **REVERT** `"Mandate expired"` |
| 3 | Guardian calls `finalizeExpiredMandate(treasury)` | Full balance swept |
| 4 | Check `finalized()` | `true` |
| 5 | Agent tries spend again | **REVERT** `"Finalized"` |

## Commands

```bash
cast call $MANDATE "mandate()(address,uint256,uint256,uint64,bool)" --rpc-url $RPC
cast call $MANDATE "finalized()(bool)" --rpc-url $RPC

cast send $MANDATE "finalizeExpiredMandate(address)" $TREASURY \
  --private-key $GUARDIAN_PRIVATE_KEY --rpc-url $RPC
```

## Audit

```bash
cast logs --rpc-url $RPC --address $MANDATE \
  "MandateFinalized(address,uint256,address)"
```

## Reference

`references/freeze-recover.md#finalize-expired`
