# Security Review — Aegis (pharos-agent-mandate)

## Trust assumptions

- **Owner** is fully trusted. The owner deploys the mandate, sets policy, can withdraw funds at any time, and controls the allowlist.
- **Agent key** is a scoped session key. It can only call `spend()` and cannot change policy or withdraw.
- **Compliance gate owner** (often the same human as mandate owner) controls the KYC allowlist when `requireKyc=true`.
- **ERC20 token** (`USDC` / `MockUSDC`) is assumed to be a standard 6-decimal token without fee-on-transfer or rebasing.

## Owner powers

| Action | Effect |
|--------|--------|
| `setMandate` | Set agent key, per-tx max, 24-hour spend window limit, expiry, KYC flag |
| `setAllowedTarget` | Allowlist or block spend recipients |
| `deposit` / `withdraw` | Fund or pull funds from the mandate at any time |
| `freeze` / `unfreeze` | Kill-switch (owner can also unfreeze) |
| `setRecovery` | Update recovery address |
| `finalizeExpiredMandate` | Sweep all tokens after expiry |

## Guardian powers

- **`freeze()`** — instant kill-switch while mandate is active.
- **`finalizeExpiredMandate(to)`** — sweep remaining balance after expiry.
- **Cannot** `withdraw`, `unfreeze`, `setMandate`, or change allowlist.

## Recovery powers

- **`finalizeExpiredMandate(to)`** only — after `block.timestamp > mandate.expiry`.
- **Cannot** freeze, withdraw during active mandate, or spend.

## Known limitations

1. **ERC20 transfer only** — `spend(target, value)` sends USDC; no arbitrary contract calls.
2. **24-hour spend window** — fixed window from `windowStart` (resets on first spend after `windowStart + 1 days`); not a sliding/rolling window.
3. **No ERC-4337** — direct EOA/agent-key transactions; smart-account abstraction is a future upgrade path.
4. **Demo token** — Atlantic deployments use owner-minted `MockUSDC`, not mainnet Circle USDC.
5. **Owner can drain** — by design; Aegis limits the **agent**, not the owner.
6. **Policy changes are instant** — owner can tighten or loosen limits without timelock in v0.1.

## Intentionally out of scope (v0.2)

- **`execute(target, value, data)`** — generalized calldata execution with per-selector policy.
- **Session key rotation** without owner intervention.
- **Multi-token** mandates.
- **On-chain denial event indexing** — failed spends revert with `Denied_(string)`; revert reasons on PharosScan are the audit trail.

## Reporting

For security issues in this repository, open a private disclosure via the hackathon / repo maintainer contact listed in `README.md`.
