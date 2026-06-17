# Smart Contract Audit Checklist — AgentMandate v0.1

Manual review matrix for `src/AgentMandate.sol` and `src/ComplianceGate.sol`.

| Area | Check | Status |
|------|-------|--------|
| Reentrancy | `spend`, `withdraw`, `finalizeExpiredMandate` use `nonReentrant` | Pass |
| Access control | Owner-only writes; agent-only `spend`; guardian freeze | Pass |
| Integer overflow | Solidity 0.8.x checked arithmetic | Pass |
| Zero addresses | Token, agent, targets, withdraw/finalize recipients validated | Pass |
| Policy invariants | `dailyCap >= perTxMax`; `expiry > now` on `setMandate` | Pass |
| KYC gate | `requireKyc` rejected when `gate == address(0)` | Pass |
| External calls | `SafeERC20` for token transfers | Pass |
| Denial audit trail | `Denied_` custom error (no misleading events) | Pass |
| Centralization | Owner can withdraw anytime — documented trust model | Accepted |
| ComplianceGate | Ownable allowlist only; no mandate integration bugs | Pass |

## Recommended follow-ups (v0.2)

- Timelock on policy loosening (raising caps, adding targets).
- Event-only indexing for successful `Executed` spends.
- Formal verification of 24-hour window accounting.

## Static analysis

Run Slither:

```bash
slither src/ --config-file slither.config.json
```

Or `npm run analyze`. Baseline output: [`docs/slither-report.txt`](slither-report.txt).
