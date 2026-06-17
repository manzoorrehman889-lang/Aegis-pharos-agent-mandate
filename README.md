# Aegis — pharos-agent-mandate

**Trust & safety layer for autonomous agent money on Pharos.**

Give any AI agent a self-custodial on-chain wallet it *cannot* abuse: programmable spending mandates, scoped session keys, compliance gating, instant kill-switch, and post-expiry recovery.

## Judge Quick Links

- Skill entry: [SKILL.md](SKILL.md)
- Live demo txs: [examples/DEMO_RESULTS.md](examples/DEMO_RESULTS.md)
- Core contract: [src/AgentMandate.sol](src/AgentMandate.sol)
- Tests: [test/AgentMandate.t.sol](test/AgentMandate.t.sol)
- Deployed AgentMandate: [0x8E5F17Ff345921A751774EeF393452A13699f2fc](https://atlantic.pharosscan.xyz/address/0x8E5F17Ff345921A751774EeF393452A13699f2fc)
- Deployed ComplianceGate: [0x4641Db9B566E8424A4D47553De9DbC3795abA5eb](https://atlantic.pharosscan.xyz/address/0x4641Db9B566E8424A4D47553De9DbC3795abA5eb)
- Demo USDC (MockUSDC): [0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb](https://atlantic.pharosscan.xyz/address/0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb)

## Judge Demo

**Run locally (one command):**

```bash
npm install
cp .env.example .env   # fill keys and addresses
npm run demo           # policy dashboard + explorer links
npm run demo -- --run  # optional: broadcast happy-path via forge script
```

**Pre-recorded Atlantic txs** — each link opens the live explorer:

1. Owner funds mandate with 100 USDC — [deposit tx](https://atlantic.pharosscan.xyz/tx/0x7ddc60aab6fad1735c1b4b98704bb1b9efa3e7cf8dc7cb6ca0521ca8985bcb6d)
2. Owner sets policy: 10 USDC/tx, 25 USDC per 24-hour spend window — [setMandate tx](https://atlantic.pharosscan.xyz/tx/0x6dadf5af10f3d81b3b6235adda4d8e623e7d3e93037ac5aae34083f1d4a603e9)
3. Agent spends 8 USDC — [`Executed` tx](https://atlantic.pharosscan.xyz/tx/0x5e81951f1fec0abf17b4787e080f29e2cc9214ac3f6af7e1a4ec26c7b4d61b8b)
4. Agent spends 10 USDC — [`Executed` tx](https://atlantic.pharosscan.xyz/tx/0x563f889d20a2b04eabf9c27ba678c470c1a355019ec2ed38cfd0d5037f89c753) (18 USDC in window)
5. Agent tries 8 USDC — blocked **`Exceeds daily limit`** — [revert tx](https://atlantic.pharosscan.xyz/tx/0x326d9c047b31c8767fabe16282abe7adfda2864792edcaccd5e7bdffcc884a1c)
6. Agent attempts 20 USDC — blocked **`Exceeds per-tx limit`** — [revert tx](https://atlantic.pharosscan.xyz/tx/0x07e53c62f3b54349892e324cce09efd0d575313031fa2f5ffce2bd536cdd6174)
7. Owner freezes mandate — [freeze tx](https://atlantic.pharosscan.xyz/tx/0x95f434e55363092f6d031f527f1c9ff25ef205d593c75f77acc9a71b039c90d1)
8. Agent spend blocked — **`Frozen`** — [revert tx](https://atlantic.pharosscan.xyz/tx/0xb86b76fc985bd7fbb100d323c5a5c9df7bb90ae8b5abf25dc50d109d07f2fa56)

> **Demo USDC:** `MockUSDC` on Atlantic — owner-minted 6-decimal test token used only for hackathon demonstration. Not Circle/mainnet USDC.

## The Problem

Handing an AI a raw private key means unlimited, irrevocable authority. One jailbreak or hallucination can drain a wallet. Aegis enforces policy **on-chain** — failed spends revert with readable errors visible on [PharosScan](https://atlantic.pharosscan.xyz). Successful actions emit `Executed`; failed actions are auditable via the failed tx revert reason.

## Quick Start

```bash
cp .env.example .env   # fill OWNER_PRIVATE_KEY, AGENT_PRIVATE_KEY

export RPC=https://atlantic.dplabs-internal.com
export USDC_ADDRESS=0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb   # demo MockUSDC

forge test -vv
```

## Deployed Contracts (Atlantic)

| Contract | Address | Verified |
|----------|---------|----------|
| MockUSDC (demo token) | [0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb](https://atlantic.pharosscan.xyz/address/0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb) | Verified |
| ComplianceGate | [0x4641Db9B566E8424A4D47553De9DbC3795abA5eb](https://atlantic.pharosscan.xyz/address/0x4641Db9B566E8424A4D47553De9DbC3795abA5eb) | Verified |
| AgentMandate | [0x8E5F17Ff345921A751774EeF393452A13699f2fc](https://atlantic.pharosscan.xyz/address/0x8E5F17Ff345921A751774EeF393452A13699f2fc) | Verified |

Full tx hashes: [examples/DEMO_RESULTS.md](examples/DEMO_RESULTS.md). Explorer: [atlantic.pharosscan.xyz](https://atlantic.pharosscan.xyz)

Deploy fresh stack (demo USDC + mandate):

```bash
forge script script/DeployDemoAtlantic.s.sol:DeployDemoAtlantic \
  --rpc-url $RPC --private-key $OWNER_PRIVATE_KEY --broadcast
```

## Why This Is a Skill, Not Just a Contract

Aegis is a **Phase 1 Skill** — an agent-operable capability layer, not a single deployable contract:

- Other agents can call this Skill **before making payments** to check policy and spend within limits.
- **x402 agents** can route invoice payments through `spend()` instead of a raw wallet.
- **Treasury agents** can use it as a spend-policy layer over deposited USDC.
- **RWA / payment / social agents** inherit the same allowlist, caps, freeze, and recovery guardrails.

```mermaid
flowchart LR
  Owner["Owner wallet"] --> Mandate["AgentMandate"]
  Agent["Agent session key"] --> Mandate
  Mandate --> USDC["Demo USDC transfer"]
  Mandate --> Gate["ComplianceGate"]
  Guardian["Guardian"] --> Mandate
  Recovery["Recovery wallet"] --> Mandate
```

## Architecture

- **AgentMandate.sol** — policy smart account; agent calls `spend()`
- **ComplianceGate.sol** — counterparty allowlist / KYC hook
- **Roles**: owner (full control), agent (spend only), guardian (freeze + post-expiry finalize), recovery (post-expiry finalize)

## Security Invariants

- Agent can **never** withdraw arbitrary funds — only `spend()` to allowlisted targets within policy.
- Agent **cannot** exceed per-tx cap (`perTxMax`).
- Agent **cannot** exceed 24-hour spend window limit (`dailyCap`).
- Agent **cannot** pay non-allowlisted targets.
- Owner or guardian can **freeze** instantly; all spends revert `Frozen`.
- Recovery (or owner/guardian) can **sweep** full balance via `finalizeExpiredMandate()` after expiry.

## Security

See [SECURITY.md](SECURITY.md) for trust assumptions, role powers, known limitations, and scope boundaries. Static analysis: [docs/audit-checklist.md](docs/audit-checklist.md) and [docs/slither-report.txt](docs/slither-report.txt).

## Tests

```bash
forge test -vv
# Unit, fuzz, and invariant tests — policy limits, allowlist, KYC, freeze, recovery
```

## Phase 2 Agent Arena Use Cases

This Skill enables future autonomous agents on Pharos:

- **Self-driving treasury agent** — 24-hour spend window limits and allowlists on recurring payouts
- **x402 shopping/payments agent** — auto-pay invoices only within mandate policy
- **DAO operations agent** — scoped session key for contributors, owner retains kill-switch
- **Compliance-bounded procurement agent** — KYC gate + vendor allowlist for regulated spend
- **RWA allocation agent** — policy-bounded transfers to approved counterparties

## Skill Engine Structure

| Layer | Path |
|-------|------|
| Entry | `SKILL.md` |
| Commands | `references/*.md` |
| Assets | `assets/mandate/`, `assets/networks.json` |

## Hackathon

Pharos Skill-to-Agent Dual Cascade — Phase 1 Skill submission.

## License

MIT
