---
name: pharos-agent-mandate
description: >
  Create a self-custodial, policy-governed on-chain wallet for an AI agent on Pharos.
  Use when you need to (1) give an agent a spending budget with on-chain limits
  (per-tx max, 24-hour spend window limit, expiry), (2) restrict who an agent can pay (allowlist /
  KYC-only counterparties), (3) let an agent auto-pay x402 invoices safely within
  policy, (4) freeze/kill an agent's spending instantly, (5) recover funds after
  mandate expiry via guardian/recovery finalization, or (6) audit successful spends
  via `Executed` events and failed spends via PharosScan revert reasons. Works on Pharos Atlantic testnet (chainId 688689). Requires Foundry.
license: MIT
---

# pharos-agent-mandate (Aegis)

Policy-governed smart account Skill for AI agents on Pharos. Give an agent a scoped session key — not your owner key — and enforce spending limits on-chain.

## Installation

```bash
git clone <repo-url> && cd pharos-agent-mandate
forge install
npm install        # optional — x402 TypeScript templates only
cp .env.example .env
# fill OWNER_PRIVATE_KEY, AGENT_PRIVATE_KEY, RECOVERY_ADDRESS
```

Then build and test:

```bash
forge build
forge test -vv
```

## Prerequisites

- **Foundry** (`cast`, `forge`) — [install guide](https://book.getfoundry.sh/getting-started/installation)
- **Node 20+** (optional, for x402 templates)
- **Wallets**: `$OWNER_PRIVATE_KEY` (deploy, configure, withdraw) and `$AGENT_PRIVATE_KEY` (spend only)
- **Testnet funds**: PHRS for gas + USDC on Atlantic

```bash
export OWNER_PRIVATE_KEY=0x...
export AGENT_PRIVATE_KEY=0x...
export RPC=https://atlantic.dplabs-internal.com
export USDC=0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb
export OWNER=$(cast wallet address --private-key $OWNER_PRIVATE_KEY)
export AGENT=$(cast wallet address --private-key $AGENT_PRIVATE_KEY)

# Atlantic live demo deployment (MockUSDC + mandate) — see examples/DEMO_RESULTS.md
export GATE=0x4641Db9B566E8424A4D47553De9DbC3795abA5eb
export MANDATE=0x8E5F17Ff345921A751774EeF393452A13699f2fc
export VENDOR=0x70997970C51812dc3A010C7d01b50e0d17dc79C8   # demo allowlisted payee

export EXPIRY_UNIX=$(($(date +%s) + 604800))   # 7 days
```

**PowerShell**

```powershell
$env:OWNER_PRIVATE_KEY = "0x..."
$env:AGENT_PRIVATE_KEY = "0x..."
$env:RPC = "https://atlantic.dplabs-internal.com"
$env:USDC = "0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb"
$env:OWNER = cast wallet address --private-key $env:OWNER_PRIVATE_KEY
$env:AGENT = cast wallet address --private-key $env:AGENT_PRIVATE_KEY

$env:GATE = "0x4641Db9B566E8424A4D47553De9DbC3795abA5eb"
$env:MANDATE = "0x8E5F17Ff345921A751774EeF393452A13699f2fc"
$env:VENDOR = "0x70997970C51812dc3A010C7d01b50e0d17dc79C8"

$env:EXPIRY_UNIX = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() + 604800
```

## Network Configuration

| Network | chainId | RPC | Explorer |
|---------|---------|-----|----------|
| Atlantic (testnet) | 688689 | `https://atlantic.dplabs-internal.com` | `https://atlantic.pharosscan.xyz` |
| Pacific (mainnet) | 1672 | `https://rpc.pharos.xyz` | `https://pharosscan.xyz` |

⚠️ **Default to Atlantic.** Pacific mainnet is listed for reference only — this Skill is tested and documented on Atlantic. Do not deploy or spend on Pacific unless the user explicitly requests mainnet and you have confirmed USDC/token addresses for Pacific separately.

Full metadata (verifier URLs, symbols): `assets/networks.json`.

### Deployed contracts (Atlantic)

| Contract | Variable | Address |
|----------|----------|---------|
| USDC (demo) | `$USDC` | `0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb` |
| ComplianceGate | `$GATE` | `0x4641Db9B566E8424A4D47553De9DbC3795abA5eb` |
| AgentMandate | `$MANDATE` | `0x8E5F17Ff345921A751774EeF393452A13699f2fc` |

> **Demo USDC:** `MockUSDC` — owner-minted 6-decimal test token on Atlantic, used only for hackathon demonstration. Mint via `DeployDemoAtlantic.s.sol` or `cast send $USDC "mint(address,uint256)" $OWNER 100000000`.

Explorer: [ComplianceGate](https://atlantic.pharosscan.xyz/address/0x4641Db9B566E8424A4D47553De9DbC3795abA5eb) · [AgentMandate](https://atlantic.pharosscan.xyz/address/0x8E5F17Ff345921A751774EeF393452A13699f2fc) · [MockUSDC](https://atlantic.pharosscan.xyz/address/0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb)

### USDC amounts (6 decimals)

All mandate limits, deposits, and spends use **raw USDC units** (same as ERC-20 `decimals()`).

| Human | Raw (`uint256`) | Used for |
|-------|-----------------|----------|
| 1 USDC | `1_000_000` | Minimum granularity |
| 8 USDC | `8_000_000` | Typical demo spend |
| 10 USDC | `10_000_000` | Default per-tx max |
| 25 USDC | `25_000_000` | Default 24-hour spend window limit (`dailyCap`) |
| 100 USDC | `100_000_000` | Typical deposit |

**Convert:** `raw = human_usdc * 1_000_000` · **Display:** `human = raw / 1_000_000`

`remainingToday()`, `mandate().dailyCap`, `windowSpent()`, and event `value` fields are all raw — divide by `1e6` before showing the user. Note: `windowSpent()` can be stale if no spend occurred in the current window — prefer `remainingToday()` or see `references/audit.md`.

## ComplianceGate ABI

Contract: `src/ComplianceGate.sol` · Target: `$GATE` on Atlantic. Owner-only allowlist used when `requireKyc=true` on the mandate (AgentMandate calls `isAllowed(target)` before transfer).

| Function | Signature | Caller | Args (order) | Returns |
|----------|-----------|--------|--------------|---------|
| `setAllowed` | `setAllowed(address,bool)` | gate owner | `account`, `status` (`true` = KYC-pass / allowed) | — |
| `setAllowedBatch` | `setAllowedBatch(address[],bool)` | gate owner | `accounts[]`, `status` | — |
| `isAllowed` | `isAllowed(address)` | view | `account` | `bool` |

**Add counterparty to gate (KYC allowlist):**

```bash
cast send $GATE "setAllowed(address,bool)" $VENDOR true \
  --private-key $OWNER_PRIVATE_KEY --rpc-url $RPC

# verify
cast call $GATE "isAllowed(address)(bool)" $VENDOR --rpc-url $RPC
```

When `requireKyc=true`, a spend requires **both** mandate allowlist (`setAllowedTarget` on `$MANDATE`) **and** gate allowlist (`setAllowed` on `$GATE`).

Event `AllowedUpdated(address,bool)` · topic0: `0x269f53c962755ac3f4797bd7a581483447883e90433e68686ee71c74195819ae`

## AgentMandate ABI (core functions)

Contract: `src/AgentMandate.sol` · Target: `$MANDATE` on Atlantic.

| Function | Signature | Caller | Args (order) | Returns |
|----------|-----------|--------|--------------|---------|
| `setMandate` | `setMandate(address,uint256,uint256,uint64,bool)` | owner | `agentKey`, `perTxMax`, `dailyCap`, `expiry`, `requireKyc` | — |
| `setAllowedTarget` | `setAllowedTarget(address,bool)` | owner | `target`, `allowed` | — |
| `setRecovery` | `setRecovery(address)` | owner | `_recovery` (treasury / multisig) | — |
| `deposit` | `deposit(uint256)` | anyone | `amount` (raw USDC) | — |
| `withdraw` | `withdraw(address,uint256)` | owner | `to`, `amount` (raw USDC) | — |
| `spend` | `spend(address,uint256)` | agent | `target`, `value` (raw USDC) | — |
| `freeze` | `freeze()` | owner or guardian | — | — |
| `unfreeze` | `unfreeze()` | owner | — | — |
| `finalizeExpiredMandate` | `finalizeExpiredMandate(address)` | owner, guardian, or recovery | `to` (treasury; not `address(0)`) | — |
| `remainingToday` | `remainingToday()` | view | — | `uint256` raw USDC left today |
| `frozen` | `frozen()` | view | — | `bool` |
| `finalized` | `finalized()` | view | — | `bool` |
| `mandate` | `mandate()` | view | — | `agentKey`, `perTxMax`, `dailyCap`, `expiry`, `requireKyc` |
| `owner` | `owner()` | view | — | `address` |
| `guardian` | `guardian()` | view | — | `address` |
| `recovery` | `recovery()` | view | — | `address` |
| `token` | `token()` | view | — | `address` (USDC) |
| `gate` | `gate()` | view | — | `address` (ComplianceGate) |
| `allowedTarget` | `allowedTarget(address)` | view | `target` | `bool` |
| `windowStart` | `windowStart()` | view | — | `uint256` unix timestamp |
| `windowSpent` | `windowSpent()` | view | — | `uint256` raw USDC (can be stale — see `references/audit.md`) |

### Roles: guardian & recovery

| Role | Set how | On-chain setter | Powers |
|------|---------|-----------------|--------|
| **Guardian** | **Deploy only** — pass `GUARDIAN_ADDRESS` to `DeployAgentMandate` constructor | **None** (immutable after deploy) | `freeze()` · `finalizeExpiredMandate()` after expiry · cannot `unfreeze()` or `withdraw()` |
| **Recovery** | Deploy (`RECOVERY_ADDRESS`) **or** post-deploy `setRecovery(address)` | `setRecovery(address)` (owner) | `finalizeExpiredMandate()` after expiry only |

There is **no `setGuardian()`** — to assign a guardian, set `export GUARDIAN_ADDRESS=0x...` **before** `forge script ... DeployAgentMandate` (use `address(0)` to disable). Recovery can be updated anytime by the owner.

**Register recovery on existing mandate:**

```bash
export TREASURY=0x...   # cold wallet or multisig

cast send $MANDATE "setRecovery(address)" $TREASURY \
  --private-key $OWNER_PRIVATE_KEY --rpc-url $RPC

# verify roles
cast call $MANDATE "guardian()(address)" --rpc-url $RPC
cast call $MANDATE "recovery()(address)" --rpc-url $RPC
```

Event `RecoveryUpdated(address)` · topic0: `0x57ac25e91f5c44c5dc4ffd6a4451c62c5e8fa8788052ecb1cb716f4d8bd706f3`

**Atlantic live mandate:** `guardian()` and `recovery()` are both `0x000…000` — only the owner can `freeze()` / `finalizeExpiredMandate()` until recovery is set or a new mandate is deployed with `GUARDIAN_ADDRESS`.

**Examples:**

```bash
# setMandate — 10 USDC/tx, 25 USDC/day, 7d expiry, no KYC
cast send $MANDATE "setMandate(address,uint256,uint256,uint64,bool)" \
  $AGENT 10000000 25000000 $EXPIRY_UNIX false \
  --private-key $OWNER_PRIVATE_KEY --rpc-url $RPC

# spend — agent pays 8 USDC to allowlisted vendor
cast send $MANDATE "spend(address,uint256)" $VENDOR 8000000 \
  --private-key $AGENT_PRIVATE_KEY --rpc-url $RPC

# freeze / withdraw / finalize / set recovery
cast send $MANDATE "freeze()" --private-key $OWNER_PRIVATE_KEY --rpc-url $RPC
cast send $MANDATE "setRecovery(address)" $TREASURY \
  --private-key $OWNER_PRIVATE_KEY --rpc-url $RPC
cast send $MANDATE "withdraw(address,uint256)" $OWNER 50000000 \
  --private-key $OWNER_PRIVATE_KEY --rpc-url $RPC
cast send $MANDATE "finalizeExpiredMandate(address)" $OWNER \
  --private-key $OWNER_PRIVATE_KEY --rpc-url $RPC

# reads — divide uint256 by 1e6 for human USDC
cast call $MANDATE "remainingToday()(uint256)" --rpc-url $RPC
cast call $MANDATE "frozen()(bool)" --rpc-url $RPC
```

More detail: `references/*.md` (deploy, set-mandate, agent-spend, freeze-recover, audit, x402).

## Quick Start

Use the **pre-deployed Atlantic contracts** above, or deploy fresh (step 1) and overwrite `$GATE` / `$MANDATE` from script output.

```bash
# 0. Env — $GATE and $MANDATE already set in Prerequisites (or deploy below)
export TREASURY=0x...   # cold wallet / multisig for post-expiry sweep
export RECOVERY_ADDRESS=$TREASURY   # used at deploy time (constructor)
export GUARDIAN_ADDRESS=0x...       # deploy-time only; use 0x0 to disable guardian

# 1. (Optional) Deploy fresh ComplianceGate + AgentMandate
#    Guardian + recovery are baked in at deploy — no setGuardian() exists.
# export GUARDIAN_ADDRESS=0xYourGuardian
# export RECOVERY_ADDRESS=0xYourTreasury
# forge script script/DeployAgentMandate.s.sol:DeployAgentMandate \
#   --rpc-url $RPC --private-key $OWNER_PRIVATE_KEY --broadcast
# export GATE=0x...   # from "ComplianceGate:" log line
# export MANDATE=0x...   # from "AgentMandate:" log line

# 1b. (Optional) Set recovery on existing $MANDATE — owner only
# cast send $MANDATE "setRecovery(address)" $TREASURY \
#   --private-key $OWNER_PRIVATE_KEY --rpc-url $RPC

# 2. Fund mandate (approve USDC, then deposit 100 USDC)
cast send $USDC "approve(address,uint256)" $MANDATE 100000000 \
  --private-key $OWNER_PRIVATE_KEY --rpc-url $RPC
cast send $MANDATE "deposit(uint256)" 100000000 \
  --private-key $OWNER_PRIVATE_KEY --rpc-url $RPC

# 3. Policy: agent key, 10 USDC/tx, 25 USDC/day, 7d expiry, no KYC gate
cast send $MANDATE "setMandate(address,uint256,uint256,uint64,bool)" \
  $AGENT 10000000 25000000 $EXPIRY_UNIX false \
  --private-key $OWNER_PRIVATE_KEY --rpc-url $RPC

# 4. Allowlist vendor
cast send $MANDATE "setAllowedTarget(address,bool)" $VENDOR true \
  --private-key $OWNER_PRIVATE_KEY --rpc-url $RPC

# 5. Agent pays vendor 8 USDC
cast send $MANDATE "spend(address,uint256)" $VENDOR 8000000 \
  --private-key $AGENT_PRIVATE_KEY --rpc-url $RPC
```

Live tx hashes (denials, freeze, setup): `examples/DEMO_RESULTS.md`.

## Event audit (`cast logs`)

**Primary audit trail:** successful spends emit `Executed`. Failed spends revert with `Denied_(string)` — show the failed tx on PharosScan (revert reason string).

| Event | Topic0 (`keccak256` of signature) | Indexed fields |
|-------|----------------------------------|----------------|
| `Executed(address,address,uint256,bytes)` | `0xa1dc87642580cbea25e2fe763fc2c9b89e791e9385f216a20ceb3fcb033e267d` | `agent`, `target` |
| `Frozen(address)` | `0x8a5c4736a33c7b7f29a2c34ea9ff9608afc5718d56f6fd6dcbd2d3711a1a4913` | `by` |
| `MandateFinalized(address,uint256,address)` | `0x5a0b99ba65ef2f43443aaf0aff4672a7f5c76edf518649e6cd4a3dba69de547e` | `to`, `by` |

The `bytes` field in `Executed` is always empty (`0x`) — `spend()` performs a simple USDC transfer, not arbitrary call execution.

```bash
# All successful agent spends (value in data — raw USDC)
cast logs --rpc-url $RPC --address $MANDATE \
  --from-block 0 \
  "Executed(address,address,uint256,bytes)"

# By topic0 hash (same filter)
cast logs --rpc-url $RPC --address $MANDATE \
  --from-block 0 \
  0xa1dc87642580cbea25e2fe763fc2c9b89e791e9385f216a20ceb3fcb033e267d

# Filter by agent key (topic1 = padded address)
# Bash: $(cast to-uint256 $AGENT)  ·  PowerShell: $(cast to-uint256 $env:AGENT)
cast logs --rpc-url $RPC --address $MANDATE \
  --from-block 0 \
  0xa1dc87642580cbea25e2fe763fc2c9b89e791e9385f216a20ceb3fcb033e267d \
  $(cast to-uint256 $AGENT)
```

Parse `value` / `remainingToday` output: **divide raw uint256 by `1_000_000`** for human USDC.

## Capability Index

| User Need | Capability | Detailed Instructions |
|-----------|------------|----------------------|
| Deploy agent mandate wallet / policy smart account / Aegis | Deploy ComplianceGate + AgentMandate | → `references/deploy.md` |
| Verify mandate contracts on explorer | `forge verify-contract` | → `references/deploy.md#verify-agentmandate` |
| Give agent a budget / fund agent wallet / deposit USDC | `deposit()` + ERC20 approve | → `references/set-mandate.md#deposit-usdc` |
| Set spending rules / limit agent to $X per day / cap per transaction | `setMandate()` | ABI table above · `references/set-mandate.md#set-mandate` |
| Allowlist recipients / only pay these addresses / vendor whitelist | `setAllowedTarget()` | ABI table above · `references/set-mandate.md#allowlist` |
| Require KYC'd counterparties only / compliant payments | `setMandate(requireKyc=true)` + `setAllowed` on gate | ComplianceGate ABI above · `references/set-mandate.md#kyc` |
| Agent pays vendor / agent spends USDC / autonomous payment | `spend()` with agent key | ABI table above · `references/agent-spend.md` |
| How much can agent still spend today / remaining budget | `remainingToday()` | ABI table above · `references/audit.md` |
| Auto-pay 402 invoice / x402 payment within policy / guarded fetch | x402 + mandate.spend | → `references/x402-guarded-pay.md` |
| Stop agent now / kill switch / freeze agent wallet | `freeze()` | ABI table above · `references/freeze-recover.md#freeze` |
| Unfreeze agent / resume spending | `unfreeze()` | → `references/freeze-recover.md#unfreeze` |
| Rotate agent key / revoke agent access / new session key | `setMandate()` new key | → `references/freeze-recover.md#rotate` |
| Withdraw funds from mandate / owner recovery | `withdraw()` | ABI table above · `references/freeze-recover.md#withdraw` |
| Mandate expired recover funds / owner disappeared / sweep stale mandate | `finalizeExpiredMandate()` | ABI table above · `references/freeze-recover.md#finalize-expired` |
| Set recovery treasury / fallback wallet for expired mandate | `setRecovery()` | Roles section + ABI table above · `references/freeze-recover.md#set-recovery` |
| Audit agent actions / spend history | `cast logs` Executed | Event audit section above · `references/audit.md#events-executed` |
| Check if mandate is finalized / funds already swept | `finalized()` | ABI table above · `references/audit.md` |
| Check if mandate is frozen | `frozen()` | ABI table above · `references/audit.md` |

## General Error Handling

### Mandate / policy reverts

| Error | Cause | Fix |
|-------|-------|-----|
| `Not agent key` | Used owner key for `spend()` | Switch to `$AGENT_PRIVATE_KEY` |
| `Frozen` | Kill-switch active | Owner calls `unfreeze()` |
| `Mandate expired` | Past `expiry` timestamp | Owner `setMandate` with new expiry, or call `finalizeExpiredMandate()` |
| `Exceeds per-tx limit` | Single tx over `perTxMax` | Lower amount or owner raises cap in `setMandate` |
| `Exceeds daily limit` | 24-hour spend window limit hit | `cast call $MANDATE "remainingToday()(uint256)" --rpc-url $RPC`; divide by `1e6`; wait for window reset |
| `Target not allowed` | Non-allowlisted recipient | Owner calls `setAllowedTarget(target, true)` |
| `Counterparty not KYC'd` | KYC gate rejected | `cast send $GATE "setAllowed(address,bool)" $VENDOR true ...` (gate owner key) |
| `Finalized` | Mandate already swept | Deploy new mandate |
| `Already finalized` | Double finalize attempt | Check `finalized()` first |

### CLI / tooling

| Error | Cause | Fix |
|-------|-------|-----|
| `connection refused` | Missing `--rpc-url` | Pass `$RPC` explicitly |
| `insufficient funds` | Low PHRS or USDC | Check balances |
| `execution reverted` | Policy denial | Match revert string to table above |
| `ERC20: insufficient allowance` | Missing approve before `deposit()` | Approve USDC to `$MANDATE` first |
| `PRIVATE_KEY not set` | Env not exported | `export OWNER_PRIVATE_KEY=0x...` |
| Verify fails immediately after deploy | Indexer lag | `sleep 10` then retry |
| `forge build` import errors | Dependencies missing | Run `forge install` after clone |

## MCP Tools (preferred agent interface)

Typed tools via the bundled MCP server — see [`mcp/README.md`](mcp/README.md).

| Tool | Purpose |
|------|---------|
| `deployMandate` | Deploy demo stack (MockUSDC + gate + mandate) |
| `setMandate` | Configure agent key and spending policy |
| `deposit` | Fund mandate with USDC |
| `allowTarget` | Allowlist a spend recipient |
| `spend` | Agent spend within policy |
| `freeze` | Kill-switch |
| `audit` | Read policy state and remaining budget |
| `finalizeExpiredMandate` | Post-expiry sweep |

Start server: `npm run mcp`

## Security Reminders

- Full security review: [SECURITY.md](SECURITY.md)

- **Never give the agent `$OWNER_PRIVATE_KEY`** — agent uses `$AGENT_PRIVATE_KEY` only
- Set **`RECOVERY_ADDRESS`** at deploy or call **`setRecovery(address)`** post-deploy — recommend a cold treasury
- **Guardian** is set **only at deploy** via `GUARDIAN_ADDRESS` (no on-chain setter); guardian can **freeze** while active and **finalize** after expiry — cannot `unfreeze()` or `withdraw()`
- **`finalizeExpiredMandate(to)` accepts any non-zero `to`** — guardian/recovery keys are authorization only, not enforced sweep destinations. Secure with multisig; see `references/freeze-recover.md#finalize-expired`
- Per-tx and 24-hour spend window limits bound blast radius if session key is compromised
- Owner can rotate agent key via `setMandate` with new `agentKey`

## Write Operation Pre-checks

Before **any** write operation (`cast send`, `forge script --broadcast`):

1. **Private key** — confirm `$OWNER_PRIVATE_KEY` or `$AGENT_PRIVATE_KEY` is set; derive address with `cast wallet address`
2. **Address** — confirm `$MANDATE`, `$GATE`, and `$USDC` are valid `0x` + 40 hex chars
3. **Network** — `--rpc-url $RPC` and `cast chain-id --rpc-url $RPC` equals `688689` (Atlantic)
4. **Balance** — PHRS for gas; USDC for deposit/spend amounts (raw units per table above)

After deploy, always **`sleep 10`** before `forge verify-contract`.
