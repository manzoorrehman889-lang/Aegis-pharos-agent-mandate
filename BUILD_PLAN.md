# `pharos-agent-mandate` (Aegis) — Phase 1 Skill Build Plan

> **Skill name:** `pharos-agent-mandate`  
> **Product name:** **Aegis** — trust & safety layer for autonomous agent money  
> **Tagline:** Give any AI agent a self-custodial on-chain wallet it *cannot* abuse — programmable spending mandates, scoped session keys, x402 auto-pay within policy, compliance gating, and an instant kill-switch.  
> **Hackathon:** Pharos Skill-to-Agent Dual Cascade — **Phase 1 (Skill)**  
> **Deadline:** June 17, 2026, 15:00 UTC (extended)  
> **Template basis:** [Pharos Skill Engine v0.1.0](https://docs.pharosnetwork.xyz/tooling-and-infrastructure/pharos-skill-engine) + [Piggy Bank Tutorial](https://docs.pharosnetwork.xyz/tooling-and-infrastructure/pharos-skill-engine/piggy-bank-tutorial)

---

## Table of Contents

1. [Executive Summary](#1-executive-summary)
2. [Judging Alignment](#2-judging-alignment)
3. [Skill Engine Folder Structure (Target State)](#3-skill-engine-folder-structure-target-state)
4. [Architecture](#4-architecture)
5. [Phase 0 — Repo Bootstrap](#5-phase-0--repo-bootstrap)
6. [Phase 1 — Smart Contracts (Write First)](#6-phase-1--smart-contracts-write-first)
7. [Phase 2 — Foundry Tests](#7-phase-2--foundry-tests)
8. [Phase 3 — Deploy & Verify on Atlantic](#8-phase-3--deploy--verify-on-atlantic)
9. [Phase 4 — Reference Files (Skill Engine Stage 2)](#9-phase-4--reference-files-skill-engine-stage-2)
10. [Phase 5 — SKILL.md (Skill Engine Stage 3)](#10-phase-5--skillmd-skill-engine-stage-3)
11. [Phase 6 — Assets, Templates & Examples](#11-phase-6--assets-templates--examples)
12. [Phase 7 — End-to-End Test Sequence](#12-phase-7--end-to-end-test-sequence)
13. [Phase 8 — Submission](#13-phase-8--submission)
14. [Timeline (3 Days)](#14-timeline-3-days)
15. [Submission Checklist](#15-submission-checklist)
16. [Risks & Scope Guards](#16-risks--scope-guards)

---

## 1. Executive Summary

### The Problem
Every agent hackathon submission assumes someone will hand an autonomous AI a raw wallet key. Banks, DAOs, and users won't — one jailbreak or hallucination can drain funds irrevocably.

### The Solution
**Aegis** is a Pharos Skill that deploys and operates an on-chain **policy smart account** (`AgentMandate.sol`). The human owner deposits USDC and sets a **Mandate** (per-tx max, 24-hour spend window limit, expiry, allowlist, optional KYC). The agent holds only a **scoped session key** and calls `spend()`. Every action is validated on-chain; violations revert with human-readable `Denied_(string)` errors visible on PharosScan. After expiry, **guardian or recovery can `finalizeExpiredMandate()`** — so funds are never stranded if the owner disappears.

### Why This Wins Phase 1
| Factor | Aegis advantage |
|--------|-----------------|
| Originality | Novel framing: trust layer, not another swap/pay skill |
| Composability | Sits *under* every other Skill (x402, RWA, payments) |
| Demo moment | On-chain denial visible on pharosscan — visceral and unique |
| Skill Engine fit | Full contract + 6 reference files + Capability Index + cast/forge commands |
| Pharos alignment | Agents at scale + on-chain payments + compliance |

### v0.1 Scope Decision (Critical)
Ship **ERC20 `spend(target, value)` only** — not full `execute(target, value, data)`. Document generalized calldata policy as v0.2. Do **not** ship full ERC-4337; document it as upgrade path (Pharos x402 facilitator already references EIP-6492).

---

## 2. Judging Alignment

| Criterion | Target score | How the Skill delivers |
|-----------|--------------|--------------------------|
| Originality | 10/10 | First reusable on-chain agent spending mandate Skill |
| Technical quality | 10/10 | Policy engine + rolling window + expiry finalization + full Foundry suite |
| Practical use case | 10/10 | Solves #1 blocker to autonomous agent money |
| Reusability | 10/10 | Wallet primitive every Phase 2 agent should use |
| Pharos deployment | 9/10 | Atlantic deploy + verify; x402 guarded pay template |
| UX / docs | 9/10 | Capability Index in plain language; 6 reference files |
| Vision alignment | 10/10 | Trust layer for agents that transact at scale |

**Weighted self-score: 9.7/10**

---

## 3. Skill Engine Folder Structure (Target State)

Follow Pharos Skill Engine conventions exactly. Contract lives in `assets/mandate/` (agent copies from here) **and** `src/` (Foundry compile path).

```
pharos-agent-mandate/
│
├── SKILL.md                              ← Agent entry point (Layer 1)
│
├── README.md                             ← Human onboarding, demo script, explorer links
├── LICENSE                               ← MIT
├── .env.example                          ← OWNER_KEY, AGENT_KEY, RPC, addresses
├── .gitignore                            ← .env, cache/, out/, node_modules/
│
├── assets/                               ← Layer 3 — raw materials
│   ├── networks.json                     ← Atlantic (688689) + Pacific (1672)
│   ├── tokens.json                       ← USDC testnet addr + 6 decimals
│   ├── mandate/
│   │   ├── AgentMandate.sol              ← Policy smart account (source of truth copy)
│   │   ├── ComplianceGate.sol            ← Counterparty allowlist / KYC hook
│   │   ├── DeployAgentMandate.s.sol      ← Forge deploy script template
│   │   └── policy.example.json           ← Human-readable mandate config
│   └── templates/
│       ├── set-mandate.ts.tpl            ← Owner: configure policy
│       ├── agent-spend.ts.tpl            ← Agent: spend within mandate (viem)
│       ├── x402-autopay-guarded.ts.tpl   ← x402 pay through mandate
│       ├── freeze.ts.tpl                 ← Owner/guardian kill-switch
│       └── finalize-expired.ts.tpl       ← Recovery sweep after mandate expiry
│
├── references/                           ← Layer 2 — command specs (one section per operation)
│   ├── deploy.md                         ← Deploy gate + mandate + verify
│   ├── set-mandate.md                    ← setMandate, setAllowedTarget, deposit
│   ├── agent-spend.md                    ← Agent spend + denial handling
│   ├── x402-guarded-pay.md               ← Policy-bounded x402 auto-pay
│   ├── freeze-recover.md                 ← freeze, unfreeze, rotate key, withdraw
│   └── audit.md                          ← remainingToday, cast logs Executed/Denied
│
├── src/                                  ← Foundry source (mirrors assets/mandate/)
│   ├── AgentMandate.sol
│   └── ComplianceGate.sol
│
├── script/
│   └── DeployAgentMandate.s.sol          ← Working deploy script
│
├── test/
│   └── AgentMandate.t.sol                ← Full policy branch coverage
│
├── foundry.toml
├── remappings.txt                        ← @openzeppelin/=lib/openzeppelin-contracts/
├── package.json                          ← viem, dotenv, @x402/fetch (dev)
│
└── examples/
    ├── grant-agent-a-budget/README.md
    ├── agent-overspend-blocked/README.md     ← Hero demo
    ├── expired-mandate-recovery/README.md    ← finalizeExpiredMandate demo
    └── guarded-x402-shopping/README.md
```

### Mapping to Skill Engine Layers

| Layer | Aegis implementation |
|-------|---------------------|
| **Layer 1** | `SKILL.md` — Prerequisites, Network Config, Capability Index, Write Pre-checks, Security |
| **Layer 2** | 6 files in `references/` — each operation: Overview → Command → Parameters → Output → Errors → Agent Guidelines |
| **Layer 3** | `assets/networks.json`, `tokens.json`, contracts, deploy script, TS templates |

---

## 4. Architecture

```
   OWNER (human)                              AGENT (AI, session key only)
        │ deposits USDC                              │ calls spend() autonomously
        │ setMandate + allowlist                       │
        ▼                                              ▼
┌──────────────────────────────────────────────────────────────────────────┐
│  AgentMandate.sol                                                         │
│                                                                           │
│  spend(target, value)  ← called by mandate.agentKey                      │
│       │                                                                   │
│       ├─ [1] msg.sender == agentKey?     else Denied "Not agent key"     │
│       ├─ [2] !frozen && !finalized?     else Denied "Frozen" / "Finalized"│
│       ├─ [3] block.timestamp ≤ expiry?   else Denied "Mandate expired"  │
│       ├─ [4] allowedTarget[target]?       else Denied "Target not allowed"│
│       ├─ [5] value ≤ perTxMax?            else Denied "Exceeds per-tx limit"│
│       ├─ [6] windowSpent + value ≤ dailyCap? else "Exceeds daily limit"  │
│       ├─ [7] !requireKyc || gate.isAllowed? else "Counterparty not KYC'd"│
│       └─ ✅ token.safeTransfer(target, value) → Executed event           │
│                                                                           │
│  Owner: setMandate · setAllowedTarget · deposit · withdraw · unfreeze    │
│  Owner OR Guardian: freeze()                                              │
│  After expiry: finalizeExpiredMandate(to) — owner | guardian | recovery  │
└───────────────────────────────┬──────────────────────────────────────────┘
                                │
                                ▼
┌──────────────────────────────────────────────────────────────────────────┐
│  PHAROS ATLANTIC (chainId 688689)                                         │
│  USDC: 0xE0BE08c77f415F577A1B3A9aD7a1Df1479564ec8 · ComplianceGate       │
│  x402 payments route through spend() → policy enforced on pay-per-call   │
└──────────────────────────────────────────────────────────────────────────┘
```

### Key Contracts

#### `AgentMandate.sol`
- **Mandate struct:** `agentKey`, `perTxMax`, `dailyCap`, `expiry`, `requireKyc`
- **Rolling 24h window:** `windowStart`, `windowSpent` — reset when `block.timestamp >= windowStart + 1 days`
- **Recovery roles:** `owner`, `guardian` (freeze only while active), `recovery` (optional — set at deploy or via `setRecovery`)
- **Expiry finalization:** `finalizeExpiredMandate(to)` — the `forceFinalize` equivalent; sweeps full USDC balance after `mandate.expiry` when owner is unresponsive
- **Events:** `Executed`, `MandateUpdated`, `TargetAllowed`, `Frozen`, `Unfrozen`, `Deposited`, `Withdrawn`, `RecoveryUpdated`, `MandateFinalized`
- **Reverts:** Custom `error Denied_(string reason)` — strings must match reference error tables exactly
- **Dependencies:** OZ `SafeERC20`, `ReentrancyGuard`

#### Expiry finalization design (closes the stranded-funds gap)

**Problem:** Expiry stops the agent (`spend` reverts `"Mandate expired"`), but if the owner disappears, USDC sits in the contract forever — `withdraw()` is owner-only and unreachable.

**Solution:** `finalizeExpiredMandate(address to)` — callable **only after** `block.timestamp > mandate.expiry`:

| Caller | When | Effect |
|--------|------|--------|
| Owner | Mandate expired | Full balance → `to`; can also use `withdraw()` anytime while alive |
| Guardian | Mandate expired | Full balance → `to`; recovery path when owner is unresponsive |
| Recovery | Mandate expired | Full balance → `to`; pre-designated treasury / multisig / DAO |

```solidity
bool public finalized;

function setRecovery(address _recovery) external onlyOwner {
    recovery = _recovery;
    emit RecoveryUpdated(_recovery);
}

/// @notice Sweep all USDC after mandate expiry — recovery when owner is gone.
function finalizeExpiredMandate(address to) external nonReentrant {
    require(block.timestamp > mandate.expiry, "Mandate not expired");
    require(!finalized, "Already finalized");
    require(
        msg.sender == owner || msg.sender == guardian || msg.sender == recovery,
        "Not authorized"
    );
    require(to != address(0), "Invalid recipient");

    finalized = true;
    uint256 amount = token.balanceOf(address(this));
    if (amount > 0) token.safeTransfer(to, amount);
    emit MandateFinalized(to, amount, msg.sender);
}
```

**Safety properties:**
- Cannot front-run or steal while mandate is **active** — call reverts `"Mandate not expired"`
- Agent cannot call it — not agent key, not in authorized set
- One-shot — `finalized` flag prevents double sweep (`"Already finalized"`)
- Owner should set `recovery` to a cold treasury or multisig at deploy time (document in README)
- While owner is alive and mandate not expired, normal `withdraw()` still works — finalization is the **fallback**, not a replacement
- `spend()` also reverts `"Finalized"` if sweep already happened — agent cannot act on a closed mandate

#### `ComplianceGate.sol`
- Ownable allowlist: `isAllowed(address)`, `setAllowed(address, bool)`, batch set
- Clean `ICompliance` interface — zk-KYC drop-in later
- Deployed once; referenced by all mandates

---

## 5. Phase 0 — Repo Bootstrap

**Est: 1–2 hours**

### Tasks

```bash
# 1. Init Foundry project
cd pharos-agent-mandate
forge init --no-commit
forge install OpenZeppelin/openzeppelin-contracts --no-commit

# 2. foundry.toml
#    solc = "0.8.20"
#    src = "src"
#    remappings = ["@openzeppelin/=lib/openzeppelin-contracts/"]

# 3. Create folder skeleton (assets/, references/, examples/)
# 4. Copy networks.json + tokens.json from Skill Engine or hand-author
# 5. npm init; add viem, dotenv, typescript, @x402/fetch
# 6. .env.example + .gitignore
```

### `assets/networks.json` (required fields)

```json
{
  "atlantic": {
    "name": "Pharos Atlantic Testnet",
    "chainId": 688689,
    "rpcUrl": "https://atlantic.dplabs-internal.com",
    "explorerUrl": "https://atlantic.pharosscan.xyz",
    "explorerApiUrl": "https://api.socialscan.io/pharos-atlantic-testnet/v1/explorer/command_api/contract",
    "nativeSymbol": "PHRS"
  },
  "pacific": {
    "name": "Pharos Pacific Mainnet",
    "chainId": 1672,
    "rpcUrl": "https://rpc.pharos.xyz",
    "explorerUrl": "https://pharosscan.xyz",
    "nativeSymbol": "PHRS"
  }
}
```

### `assets/tokens.json`

```json
{
  "atlantic": {
    "USDC": {
      "address": "0xE0BE08c77f415F577A1B3A9aD7a1Df1479564ec8",
      "decimals": 6,
      "symbol": "USDC"
    }
  }
}
```

### `.env.example`

```bash
# Owner wallet — deploys, sets mandate, can withdraw/freeze/unfreeze
OWNER_PRIVATE_KEY=0x...

# Agent session key — ONLY this key can call spend(); never give owner key to agent
AGENT_PRIVATE_KEY=0x...

# Optional guardian — freeze only (while mandate active)
GUARDIAN_PRIVATE_KEY=0x...

# Optional recovery — can finalizeExpiredMandate after expiry (treasury / multisig)
RECOVERY_ADDRESS=0x...

RPC=https://atlantic.dplabs-internal.com
CHAIN_ID=688689

# Filled after deploy
USDC_ADDRESS=0xE0BE08c77f415F577A1B3A9aD7a1Df1479564ec8
COMPLIANCE_GATE_ADDRESS=
MANDATE=
```

### Exit criteria
- [ ] `forge build` succeeds (empty or stub contracts)
- [ ] Folder structure matches Section 3
- [ ] `assets/networks.json` and `tokens.json` valid JSON

---

## 6. Phase 1 — Smart Contracts (Write First)

**Est: 4–6 hours | Critical path**

Per Skill Engine Stage 1: *"The contract is the source of truth. Every public function and event becomes a command in the reference."*

### 6.1 Implementation order

1. `ComplianceGate.sol` — simple, reusable, test independently
2. `AgentMandate.sol` — core policy engine
3. Copy both to `assets/mandate/` (Skill Engine convention)
4. `script/DeployAgentMandate.s.sol`

### 6.2 `AgentMandate.sol` — public API (every function → reference section)

| Function | Caller | Reference file |
|----------|--------|----------------|
| `constructor(token, gate, guardian, recovery)` | Deployer | `deploy.md` |
| `setMandate(agentKey, perTxMax, dailyCap, expiry, requireKyc)` | Owner | `set-mandate.md` |
| `setAllowedTarget(target, status)` | Owner | `set-mandate.md#allowlist` |
| `setRecovery(recovery)` | Owner | `freeze-recover.md#set-recovery` |
| `deposit(amount)` | Anyone | `set-mandate.md#deposit` |
| `withdraw(to, amount)` | Owner | `freeze-recover.md#withdraw` |
| `finalizeExpiredMandate(to)` | Owner, Guardian, or Recovery (after expiry) | `freeze-recover.md#finalize-expired` |
| `freeze()` | Owner or Guardian | `freeze-recover.md#freeze` |
| `unfreeze()` | Owner | `freeze-recover.md#unfreeze` |
| `spend(target, value)` | Agent key | `agent-spend.md` |
| `remainingToday()` | Anyone (view) | `audit.md` |
| `mandate()` | View | `audit.md` |
| `frozen()` | View | `audit.md` |
| `finalized()` | View | `audit.md` |
| `recovery()` | View | `audit.md` |
| `allowedTarget(addr)` | View | `audit.md` |

### 6.3 Exact revert strings (must match reference error tables)

| Revert string | Trigger |
|---------------|---------|
| `Not agent key` | `msg.sender != mandate.agentKey` |
| `Frozen` | `frozen == true` |
| `Finalized` | `finalized == true` (mandate swept after expiry) |
| `Mandate expired` | `block.timestamp > mandate.expiry` |
| `Target not allowed` | `!allowedTarget[target]` |
| `Exceeds per-tx limit` | `value > mandate.perTxMax` |
| `Exceeds daily limit` | `windowSpent + value > mandate.dailyCap` |
| `Counterparty not KYC'd` | `requireKyc && !gate.isAllowed(target)` |
| `Not owner` | Owner-only functions |
| `Not authorized` | `freeze()` or `finalizeExpiredMandate()` from unauthorized caller |
| `Mandate not expired` | `finalizeExpiredMandate()` before `mandate.expiry` |
| `Already finalized` | Second call to `finalizeExpiredMandate()` |
| `Invalid recipient` | `finalizeExpiredMandate(address(0))` |

### 6.4 Deploy script template (`script/DeployAgentMandate.s.sol`)

```solidity
// Deploy order: ComplianceGate → AgentMandate(token, gate, guardian, recovery)
// Log: gate address, mandate address, owner, token, guardian, recovery
// Constructor args for verify:
//   Gate: none (or owner in constructor)
//   Mandate: abi-encode (address token, address gate, address guardian, address recovery)
// Recommend: set recovery to treasury/multisig; guardian can finalize if owner disappears
```

### Exit criteria
- [ ] `forge build` clean, no warnings
- [ ] Contracts copied to `assets/mandate/`
- [ ] Every revert string documented in a draft error table

---

## 7. Phase 2 — Foundry Tests

**Est: 3–4 hours | Credibility proof for judges**

One test per policy branch. Name tests after the denial reason for readability.

### Test matrix (`test/AgentMandate.t.sol`)

| # | Test name | Expected outcome |
|---|-----------|------------------|
| 1 | `test_spend_happyPath` | Agent spends within all limits → `Executed` |
| 2 | `test_spend_denied_notAgentKey` | Wrong key → `Denied_("Not agent key")` |
| 3 | `test_spend_denied_frozen` | After `freeze()` → `Denied_("Frozen")` |
| 4 | `test_spend_denied_expired` | `expiry` in past → `Denied_("Mandate expired")` |
| 5 | `test_spend_denied_targetNotAllowed` | Non-allowlisted → `Denied_("Target not allowed")` |
| 6 | `test_spend_denied_exceedsPerTx` | `value > perTxMax` → `Denied_("Exceeds per-tx limit")` |
| 7 | `test_spend_denied_exceedsDaily` | Cumulative over cap → `Denied_("Exceeds daily limit")` |
| 8 | `test_dailyWindow_resetsAfter24h` | Warp 24h → cap resets, spend succeeds |
| 9 | `test_spend_denied_kycRequired` | `requireKyc` + non-allowed target → denied |
| 10 | `test_guardianCanFreeze_notWithdraw` | Guardian freezes OK; withdraw reverts |
| 11 | `test_ownerWithdraw` | Owner withdraws full balance (anytime, mandate active or expired) |
| 12 | `test_remainingToday` | View matches internal accounting |
| 13 | `test_deposit_increasesBalance` | ERC20 transferFrom works |
| 14 | `test_deniedEventEmitted` | Denial emits `Denied` before revert |
| 15 | `test_finalizeExpired_ownerSucceeds` | After warp past expiry, owner sweeps full balance |
| 16 | `test_finalizeExpired_guardianSucceeds` | Guardian finalizes when owner unresponsive |
| 17 | `test_finalizeExpired_recoverySucceeds` | Recovery address sweeps after expiry |
| 18 | `test_finalizeExpired_deniedBeforeExpiry` | Reverts `"Mandate not expired"` |
| 19 | `test_finalizeExpired_deniedUnauthorized` | Random caller reverts `"Not authorized"` |
| 20 | `test_finalizeExpired_deniedTwice` | Second call reverts `"Already finalized"` |
| 21 | `test_spend_denied_afterFinalized` | Agent cannot spend after finalization |

### Test helpers
- Deploy mock ERC20 (6 decimals) or use forge std mock
- `ComplianceGate` with pre-set allowed addresses
- `vm.prank(agentKey)` for agent calls
- `vm.warp()` for expiry and window tests

### Exit criteria
- [ ] `forge test -vv` — all green
- [ ] Coverage of every revert string in Section 6.3

---

## 8. Phase 3 — Deploy & Verify on Atlantic

**Est: 2 hours**

### Pre-deploy checklist (Write Operation Pre-checks)

```bash
export OWNER_PRIVATE_KEY=0x...
export RPC=https://atlantic.dplabs-internal.com
export DEPLOYER=$(cast wallet address --private-key $OWNER_PRIVATE_KEY)

# 1. Private key set
# 2. Address confirmed
cast balance $DEPLOYER --rpc-url $RPC --ether

# 3. Network = Atlantic 688689
cast chain-id --rpc-url $RPC

# 4. Sufficient PHRS for gas + USDC for demo deposit
cast call 0xE0BE08c77f415F577A1B3A9aD7a1Df1479564ec8 \
  "balanceOf(address)(uint256)" $DEPLOYER --rpc-url $RPC
```

### Deploy sequence

```bash
forge script script/DeployAgentMandate.s.sol:DeployAgentMandate \
  --rpc-url $RPC \
  --private-key $OWNER_PRIVATE_KEY \
  --broadcast
```

### Verify (mandatory — Skill Engine pattern)

```bash
sleep 10

# ComplianceGate
forge verify-contract <GATE_ADDRESS> src/ComplianceGate.sol:ComplianceGate \
  --chain-id 688689 \
  --verifier-url https://api.socialscan.io/pharos-atlantic-testnet/v1/explorer/command_api/contract \
  --verifier blockscout

# AgentMandate (with constructor args)
forge verify-contract <MANDATE_ADDRESS> src/AgentMandate.sol:AgentMandate \
  --chain-id 688689 \
  --verifier-url https://api.socialscan.io/pharos-atlantic-testnet/v1/explorer/command_api/contract \
  --verifier blockscout \
  --constructor-args $(cast abi-encode "constructor(address,address,address,address)" \
    0xE0BE08c77f415F577A1B3A9aD7a1Df1479564ec8 <GATE_ADDRESS> <GUARDIAN_OR_ZERO> <RECOVERY_OR_ZERO>)
```

### Record in README

| Contract | Address | Tx hash | Verified |
|----------|---------|---------|----------|
| ComplianceGate | `0x...` | `0x...` | ✅ |
| AgentMandate | `0x...` | `0x...` | ✅ |

### Exit criteria
- [ ] Both contracts live on Atlantic
- [ ] Green verified badge on pharosscan
- [ ] Addresses in README + `.env.example` comments

---

## 9. Phase 4 — Reference Files (Skill Engine Stage 2)

**Est: 4–5 hours | Heavily judged**

Every section in every reference file follows the **Piggy Bank template** exactly:

```
## <Operation Name>
### Overview
### Command Template        ← bash code block, real cast/forge commands
### Parameters              ← table
### Output Parsing          ← table
### Error Handling          ← table, exact revert strings
> **Agent Guidelines**:     ← numbered checklist
```

Global header on every reference file:

```markdown
> **Network Configuration**: `<rpc>` from `assets/networks.json` → `atlantic.rpcUrl`
> **Private Key**: Pass explicitly via `--private-key $PRIVATE_KEY`. Foundry does NOT read env automatically.
> **USDC decimals**: 6 — convert human amounts: `amount_raw = amount_usdc * 10^6`
```

---

### 9.1 `references/deploy.md`

| Section | Content |
|---------|---------|
| Deploy ComplianceGate | `forge script` + console.log address |
| Deploy AgentMandate | Constructor: token, gate, guardian |
| Verify ComplianceGate | `sleep 10` + `forge verify-contract` |
| Verify AgentMandate | With `--constructor-args` |

**Agent Guidelines highlight:** Copy `assets/mandate/*.sol` to user project `src/` before deploy.

---

### 9.2 `references/set-mandate.md`

| Section | Anchor | Command |
|---------|--------|---------|
| Set Mandate | `#set-mandate` | `cast send $MANDATE "setMandate(address,uint256,uint256,uint64,bool)" ...` |
| Allowlist Target | `#allowlist` | `cast send $MANDATE "setAllowedTarget(address,bool)" $TARGET true` |
| KYC requirement | `#kyc` | Document `requireKyc=true` + gate setup |
| Deposit USDC | `#deposit` | Approve + `cast send $MANDATE "deposit(uint256)" $AMOUNT` |
| Read mandate state | `#read-mandate` | `cast call $MANDATE "mandate()(address,uint256,uint256,uint64,bool)"` |

**Parameter notes:**
- `perTxMax` / `dailyCap` in **raw USDC units** (6 decimals): 10 USDC = `10000000`
- `expiry` = Unix timestamp: `cast to-uint256 $(date -d '+7 days' +%s)` (or document fixed example)

**Error handling rows:** `Not owner`, `insufficient funds`, ERC20 approve missing

---

### 9.3 `references/agent-spend.md` ← Hero reference

| Section | Content |
|---------|---------|
| Agent Spend | `cast send $MANDATE "spend(address,uint256)" $TARGET $AMOUNT --private-key $AGENT_PRIVATE_KEY` |
| Check remaining budget | `cast call $MANDATE "remainingToday()(uint256)"` |
| Simulate denial first | `cast call` with `--from $AGENT_ADDRESS` if supported, or document expected revert |

**Error handling — complete table (copy from contract):**

| Error | Cause | Suggested Action |
|-------|-------|------------------|
| `Not agent key` | Used owner key instead of agent key | Switch to `$AGENT_PRIVATE_KEY` |
| `Frozen` | Owner/guardian activated kill-switch | Contact owner; unfreeze required |
| `Finalized` | Mandate swept after expiry | Funds already recovered; no further agent spends |
| `Mandate expired` | Past `expiry` timestamp | Owner renews via `setMandate`, withdraws, or waits for guardian/recovery finalize |
| `Target not allowed` | Recipient not on allowlist | Owner calls `setAllowedTarget(target, true)` |
| `Exceeds per-tx limit` | Single spend too large | Reduce amount or owner raises `perTxMax` |
| `Exceeds daily limit` | Rolling 24h cap hit | Wait for window reset or check `remainingToday()` |
| `Counterparty not KYC'd` | `requireKyc` and gate rejected | Add to ComplianceGate or pick allowed vendor |

**Agent Guidelines:**
1. Always use `$AGENT_PRIVATE_KEY`, never owner key
2. Before spend: call `remainingToday()` and confirm amount ≤ min(remaining, perTxMax)
3. On revert: extract reason, emit explorer link to failed tx, suggest fix from table
4. On success: show `Executed` event tx link

---

### 9.4 `references/x402-guarded-pay.md`

| Section | Content |
|---------|---------|
| Overview | When agent hits HTTP 402, payment goes through `mandate.spend(payTo, amount)` not raw transfer |
| Setup | Install `@x402/fetch`; configure facilitator for Pharos Atlantic |
| Guarded fetch template | From `assets/templates/x402-autopay-guarded.ts.tpl` |
| Policy alignment | Payment must pass same allowlist + caps as manual spend |

**Agent Guidelines:**
1. Ensure x402 `payTo` address is allowlisted via `setAllowedTarget`
2. Ensure invoice amount ≤ `remainingToday()` and ≤ `perTxMax`
3. If 402 payment reverts, surface on-chain denial reason

---

### 9.5 `references/freeze-recover.md`

| Section | Content |
|---------|---------|
| Freeze (kill-switch) | `#freeze` — owner OR guardian |
| Unfreeze | `#unfreeze` — owner only |
| Rotate agent key | `#rotate` — `setMandate` with new `agentKey` |
| Withdraw | `#withdraw` — owner pulls USDC out (partial or full, anytime) |
| Set recovery address | `#set-recovery` — owner sets treasury / multisig fallback |
| **Finalize expired mandate** | `#finalize-expired` — **`finalizeExpiredMandate(to)`** after expiry |
| Set guardian | Document at deploy; guardian can freeze while active, finalize after expiry |

#### `#finalize-expired` — reference section spec

**Overview:** When `mandate.expiry` has passed, the agent can no longer spend. If the owner is unresponsive (lost keys, left org), guardian or recovery can sweep all remaining USDC to a safe address. This is the mandatory liveness/recovery path — analogous to `forceFinalize` in time-locked vault patterns.

**Command Template:**

```bash
# 1. Confirm mandate is expired
cast call $MANDATE "mandate()(address,uint256,uint256,uint64,bool)" --rpc-url $RPC
# compare expiry (field 4) to: cast to-uint256 $(date +%s)

# 2. Confirm not already finalized
cast call $MANDATE "finalized()(bool)" --rpc-url $RPC

# 3. Sweep (use guardian OR recovery key if owner unavailable)
cast send $MANDATE "finalizeExpiredMandate(address)" $TREASURY \
  --private-key $GUARDIAN_PRIVATE_KEY \
  --rpc-url $RPC
```

**Error Handling:**

| Error | Cause | Suggested Action |
|-------|-------|------------------|
| `Mandate not expired` | Too early | Wait until `block.timestamp > mandate.expiry`; owner can use `withdraw()` instead |
| `Already finalized` | Funds already swept | Check recipient balance; query `MandateFinalized` event |
| `Not authorized` | Caller is not owner/guardian/recovery | Use correct key; owner should have set `recovery` at deploy |
| `Invalid recipient` | `to` is zero address | Provide valid treasury address |

> **Agent Guidelines:**
> 1. Before finalize: verify expiry passed via `mandate()` and `finalized() == false`
> 2. Prefer owner `withdraw()` while owner is available — finalize is the **fallback**
> 3. Recommend setting `recovery` to cold treasury at deploy; document in README
> 4. After success: show `MandateFinalized` event + explorer link; confirm USDC balance is 0

---

### 9.6 `references/audit.md`

| Section | Content |
|---------|---------|
| Remaining daily budget | `remainingToday()` |
| Mandate status | `mandate()`, `frozen()`, `finalized()`, `windowSpent()` |
| Query Executed events | `#events-executed` — `cast logs ... "Executed(...)"` |
| Query Denied events | `#events-denied` — `cast logs ... "Denied(...)"` |
| Query MandateFinalized events | `#events-finalized` — recovery audit trail |
| Spend report | Combine Executed logs + USDC amounts / 1e6 |

**Denied event note:** `Denied` emits before revert but is rolled back on failed spends. For audit of denials, use PharosScan failed-tx revert reasons. Successful spends emit durable `Executed` events.

---

## 10. Phase 5 — SKILL.md (Skill Engine Stage 3)

**Est: 2 hours**

### Frontmatter (agentskills.io-compliant)

```yaml
---
name: pharos-agent-mandate
description: >
  Create a self-custodial, policy-governed on-chain wallet for an AI agent on Pharos.
  Use when you need to (1) give an agent a spending budget with on-chain limits
  (per-tx max, daily cap, expiry), (2) restrict who an agent can pay (allowlist /
  KYC-only counterparties), (3) let an agent auto-pay x402 invoices safely within
  policy, or (4) freeze/kill an agent's spending instantly, (5) recover funds after
  mandate expiry via guardian/recovery finalization, and audit every action including
  denials. Works on Pharos Atlantic testnet (chainId 688689). Requires Foundry.
license: MIT
---
```

### Body sections (mirror Skill Engine + Piggy Bank)

1. **Prerequisites** — Foundry, Node 20+ (for x402 template), OWNER + AGENT keys, testnet PHRS + USDC
2. **Network Configuration** — pointer to `assets/networks.json`
3. **Capability Index** — full table (below)
4. **General Error Handling** — pointer to Skill Engine global errors + mandate-specific
5. **Security Reminders** — agent never gets owner key; guardian can freeze + finalize after expiry; set recovery address at deploy; caps bound blast radius
6. **Write Operation Pre-checks** — mandatory 4-step sequence before any tx

### Write Operation Pre-checks (copy Skill Engine pattern)

Before ANY write operation (`cast send`, `forge script --broadcast`):

1. **Private key** — confirm `$OWNER_PRIVATE_KEY` or `$AGENT_PRIVATE_KEY` is set; derive address with `cast wallet address`
2. **Address** — confirm target contract address format `0x` + 40 hex
3. **Network** — confirm `--rpc-url` matches `assets/networks.json` and `cast chain-id` = 688689
4. **Balance** — PHRS for gas; USDC for deposit/spend amounts

Deploy → verify: always **`sleep 10`** between broadcast and `forge verify-contract`.

### Capability Index (complete)

| User Need | Capability | Detailed Instructions |
|-----------|------------|----------------------|
| Deploy agent mandate wallet / policy smart account / Aegis | Deploy ComplianceGate + AgentMandate | → `references/deploy.md` |
| Verify mandate contracts on explorer | `forge verify-contract` | → `references/deploy.md#verify` |
| Give agent a budget / fund agent wallet / deposit USDC | `deposit()` + ERC20 approve | → `references/set-mandate.md#deposit` |
| Set spending rules / limit agent to $X per day / cap per transaction | `setMandate()` | → `references/set-mandate.md#set-mandate` |
| Allowlist recipients / only pay these addresses / vendor whitelist | `setAllowedTarget()` | → `references/set-mandate.md#allowlist` |
| Require KYC'd counterparties only / compliant payments | `setMandate(requireKyc=true)` + gate | → `references/set-mandate.md#kyc` |
| Agent pays vendor / agent spends USDC / autonomous payment | `spend()` with agent key | → `references/agent-spend.md` |
| How much can agent still spend today / remaining budget | `remainingToday()` | → `references/audit.md` |
| Auto-pay 402 invoice / x402 payment within policy / guarded fetch | x402 + mandate.spend | → `references/x402-guarded-pay.md` |
| Stop agent now / kill switch / freeze agent wallet | `freeze()` | → `references/freeze-recover.md#freeze` |
| Unfreeze agent / resume spending | `unfreeze()` | → `references/freeze-recover.md#unfreeze` |
| Rotate agent key / revoke agent access / new session key | `setMandate()` new key | → `references/freeze-recover.md#rotate` |
| Withdraw funds from mandate / owner recovery | `withdraw()` | → `references/freeze-recover.md#withdraw` |
| Mandate expired recover funds / owner disappeared / sweep stale mandate | `finalizeExpiredMandate()` | → `references/freeze-recover.md#finalize-expired` |
| Set recovery treasury / fallback wallet for expired mandate | `setRecovery()` | → `references/freeze-recover.md#set-recovery` |
| Audit agent actions / spend history | `cast logs` Executed + PharosScan failed-tx links | → `references/audit.md#events-executed` |
| Check if mandate is finalized / funds already swept | `finalized()` | → `references/audit.md` |
| Check if mandate is frozen | `frozen()` | → `references/audit.md` |

---

## 11. Phase 6 — Assets, Templates & Examples

**Est: 2–3 hours**

### 11.1 `assets/mandate/policy.example.json`

```json
{
  "agentKey": "0x...",
  "perTxMaxUsdc": 10,
  "dailyCapUsdc": 25,
  "expiryDays": 7,
  "requireKyc": true,
  "recovery": "0xTreasuryMultisig...",
  "allowedTargets": ["0xVendor1...", "0xVendor2..."]
}
```

Agent converts USDC fields to raw units before `cast send`.

### 11.2 TypeScript templates (`assets/templates/`)

| Template | Purpose |
|----------|---------|
| `set-mandate.ts.tpl` | Owner configures policy via viem |
| `agent-spend.ts.tpl` | Agent signs spend with session key |
| `x402-autopay-guarded.ts.tpl` | Intercept 402 → mandate.spend |
| `freeze.ts.tpl` | One-click kill-switch |
| `finalize-expired.ts.tpl` | Guardian/recovery sweep after expiry |

Follow Skill Engine `template_write.ts.tpl` patterns: read RPC from env, never hardcode keys.

### 11.3 Examples (README-only walkthroughs)

#### `examples/grant-agent-a-budget/README.md`
Prompt sequence: deploy → deposit 100 USDC → setMandate(10/tx, 25/day, 7d) → allowlist vendor

#### `examples/agent-overspend-blocked/README.md` ← **Hero demo**
1. Agent spends 8 USDC ✅
2. Agent tries 20 USDC ❌ `Exceeds daily limit`
3. Agent tries non-allowlisted ❌ `Target not allowed`
4. Include pharosscan links to Denied events

#### `examples/expired-mandate-recovery/README.md`
1. Deploy with recovery = treasury address
2. Fund mandate, set short expiry (demo: 5 min or warp in test)
3. Wait for expiry → agent spend fails `"Mandate expired"`
4. Guardian (or recovery) calls `finalizeExpiredMandate(treasury)` ✅
5. Show `MandateFinalized` on pharosscan — no stranded USDC

#### `examples/guarded-x402-shopping/README.md`
Agent fetches paid API; payment routes through mandate; succeeds within cap

---

## 12. Phase 7 — End-to-End Test Sequence

**Est: 2 hours | Run exactly like Piggy Bank tutorial Step 4**

Use Claude Code or Cursor agent inside skill folder. Prompts in order:

### Setup (once)

```bash
export OWNER_PRIVATE_KEY=0x...
export AGENT_PRIVATE_KEY=0x...
export RPC=https://atlantic.dplabs-internal.com
export USDC=0xE0BE08c77f415F577A1B3A9aD7a1Df1479564ec8
```

### Prompt sequence

| Step | User prompt | Expected agent behavior |
|------|-------------|------------------------|
| 1 | "Deploy an agent mandate wallet on Pharos Atlantic" | Reads deploy.md, runs forge script, returns addresses + explorer links |
| 2 | "Deposit 100 USDC into mandate 0x..." | Approves + deposit(), confirms balance |
| 3 | "Set mandate: agent key 0xAgent, max 10 USDC per tx, 25 per day, expires in 7 days" | setMandate with raw units |
| 4 | "Allowlist vendor 0xVendor" | setAllowedTarget |
| 5 | "Agent pays vendor 8 USDC from mandate" | spend with AGENT key ✅ |
| 6 | "How much budget is left today?" | remainingToday() → ~17 USDC |
| 7 | "Agent pays vendor 20 USDC" | **REVERT** — agent explains "Exceeds daily limit", shows tx |
| 8 | "Agent pays 0xRandom 1 USDC" | **REVERT** — "Target not allowed" |
| 9 | "Freeze the agent mandate now" | freeze() with owner key |
| 10 | "Agent pays vendor 1 USDC" | **REVERT** — "Frozen" |
| 11 | "Show all denied and executed actions for mandate 0x..." | cast logs both event types |
| 12 | (Optional) "Mandate expired — sweep remaining USDC to treasury" | verify expiry + `finalizeExpiredMandate(treasury)` with guardian/recovery key |

### Common errors (document in README)

| Error | Fix |
|-------|-----|
| `Not agent key` | Agent used owner key for spend |
| `insufficient funds` | Need PHRS gas or USDC balance |
| `ERC20: insufficient allowance` | Run approve before deposit |
| verify fails | `sleep 10` and retry |

---

## 13. Phase 8 — Submission

**Est: 30 min submit**

### DoraHacks submission

- [ ] Public GitHub repo URL
- [ ] Short description emphasizing composability + on-chain denial demo
- [ ] Deployed contract addresses on Atlantic
- [ ] Submit before **June 17, 15:00 UTC**

---

## 14. Timeline (3 Days)

| Day | Phases | Hours | Deliverable |
|-----|--------|-------|-------------|
| **Day 1** | 0 + 1 + 2 | 8–10h | Contracts + green tests |
| **Day 2** | 3 + 4 | 6–8h | Deployed verified + all reference files |
| **Day 3** | 5 + 6 + 7 + 8 | 8–10h | SKILL.md, examples, e2e pass, submit |

### Critical path
```
Contracts (1) → Tests (2) → Deploy (3) → agent-spend.md + denial demo (7)
```
Protect Day 3 morning for SKILL.md Capability Index polish — heavily judged.

---

## 15. Submission Checklist

### Skill Engine compliance
- [ ] `SKILL.md` frontmatter valid; description states what + when (triggers)
- [ ] Capability Index: natural language + synonyms; every row → reference anchor
- [ ] 6 reference files: every public write + key reads + events + verify
- [ ] Every reference section: Overview, Command, Parameters, Output, Errors, Agent Guidelines
- [ ] Write Operation Pre-checks in SKILL.md
- [ ] `sleep 10` documented before verify
- [ ] Revert strings in error tables match contract **exactly**
- [ ] `assets/networks.json` + `assets/tokens.json` present
- [ ] Contracts in `assets/mandate/` AND `src/`

### Technical
- [ ] `forge build` clean
- [ ] `forge test` all green (21+ tests)
- [ ] Deployed + verified on Atlantic
- [ ] Addresses + tx hashes in README
- [ ] No hardcoded private keys in repo

### Demo & docs
- [ ] README: thesis, install, example prompts, explorer links
- [ ] 4 examples/ walkthroughs (incl. expired-mandate-recovery)
- [ ] E2e denial demo reproducible
- [ ] Public repo pushed
- [ ] DoraHacks submitted

---

## 16. Risks & Scope Guards

| Risk | Mitigation |
|------|------------|
| ERC-4337 scope creep | v0.1 = direct session key + `spend()`; document 4337 as upgrade |
| Rolling window bugs | Explicit Foundry tests; keep fixed 24h window |
| Reference file drift | Generate error table from contract source; single source of truth |
| Verify race | Always `sleep 10` |
| x402 integration complexity | Template optional for submit; manual spend demo is sufficient fallback |
| Time crunch | If behind: cut x402 example first, never cut tests or agent-spend.md |
| Stranded funds after expiry | `finalizeExpiredMandate()` — owner, guardian, or recovery after expiry; set recovery at deploy |
| Owner disappears | Guardian or recovery sweeps to treasury; document in README + example |
| zk-KYC unavailable | ComplianceGate allowlist with clean `isAllowed` interface |

### Explicitly OUT of scope for Phase 1
- Generalized `execute(target, value, data)` with calldata policies
- Full ERC-4337 / paymaster / bundler
- Multi-token mandates (USDC only for v0.1)
- Upgradeable proxies
- Mainnet Pacific deploy (optional stretch)

### Phase 2 story (Agent Arena — one paragraph for README)
Deploy a **Self-Driving Treasury Agent** that holds funds in Aegis, earns via x402 paywall Skill, pays upstream data through guarded x402, allocates to RWA vault within daily cap, can be frozen by owner at any time, and returns unspent funds to treasury via `finalizeExpiredMandate` when the mandate expires.

---

## Appendix A — Quick Command Reference

```bash
# ── SETUP ──────────────────────────────────────────────────────────
export OWNER_PRIVATE_KEY=0x...
export AGENT_PRIVATE_KEY=0x...
export RPC=https://atlantic.dplabs-internal.com
export OWNER=$(cast wallet address --private-key $OWNER_PRIVATE_KEY)
export AGENT=$(cast wallet address --private-key $AGENT_PRIVATE_KEY)
export USDC=0xE0BE08c77f415F577A1B3A9aD7a1Df1479564ec8

# ── DEPLOY ─────────────────────────────────────────────────────────
forge script script/DeployAgentMandate.s.sol:DeployAgentMandate \
  --rpc-url $RPC --private-key $OWNER_PRIVATE_KEY --broadcast

# ── VERIFY ─────────────────────────────────────────────────────────
sleep 10
forge verify-contract <ADDR> src/AgentMandate.sol:AgentMandate \
  --chain-id 688689 \
  --verifier-url https://api.socialscan.io/pharos-atlantic-testnet/v1/explorer/command_api/contract \
  --verifier blockscout \
  --constructor-args $(cast abi-encode "constructor(address,address,address,address)" $USDC <GATE> <GUARDIAN> <RECOVERY>)

# ── SET MANDATE (10 USDC tx max, 25 daily, example values) ───────
cast send $MANDATE \
  "setMandate(address,uint256,uint256,uint64,bool)" \
  $AGENT 10000000 25000000 $(($(date +%s)+604800)) true \
  --private-key $OWNER_PRIVATE_KEY --rpc-url $RPC

# ── AGENT SPEND (8 USDC) ───────────────────────────────────────────
cast send $MANDATE "spend(address,uint256)" $VENDOR 8000000 \
  --private-key $AGENT_PRIVATE_KEY --rpc-url $RPC

# ── AUDIT DENIED EVENTS ────────────────────────────────────────────
cast logs --rpc-url $RPC --address $MANDATE \
  "Denied(address,address,uint256,string)"

# ── FINALIZE EXPIRED (after mandate.expiry — guardian or recovery) ─
cast send $MANDATE "finalizeExpiredMandate(address)" $TREASURY \
  --private-key $GUARDIAN_PRIVATE_KEY --rpc-url $RPC

# ── FREEZE ─────────────────────────────────────────────────────────
cast send $MANDATE "freeze()" \
  --private-key $OWNER_PRIVATE_KEY --rpc-url $RPC
```

---

## Appendix B — Reference File Section Template (copy-paste starter)

Use this for each new operation section:

```markdown
## <Operation Name>

### Overview
<One paragraph: what, who calls it, when to use.>

### Command Template

\`\`\`bash
cast send <MANDATE_ADDRESS> "<signature>" <args> \
  --private-key $OWNER_PRIVATE_KEY \
  --rpc-url $RPC
\`\`\`

### Parameters

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `<MANDATE_ADDRESS>` | address | Yes | Deployed AgentMandate address |

### Output Parsing

| Field | Description |
|-------|-------------|
| `status` | `1` = success |
| `transactionHash` | Link: `<explorerUrl>/tx/<hash>` |

### Error Handling

| Error Signature | Cause | Suggested Action |
|----------------|-------|------------------|
| `execution reverted: Not owner` | Wrong key | Use `$OWNER_PRIVATE_KEY` |

> **Agent Guidelines**:
> 1. Complete Write Operation Pre-checks (see SKILL.md)
> 2. ...
> 3. After success, show explorer link
```

---

*End of build plan. Start with Phase 0 bootstrap, then Phase 1 contracts — everything else derives from the contract API.*
