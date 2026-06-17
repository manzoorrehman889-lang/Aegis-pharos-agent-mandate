# Freeze and Recovery Operation Instructions

> **Network**: Atlantic testnet · `assets/networks.json` → `atlantic.rpcUrl`

---

## Environment

**Bash / Git Bash / WSL**

```bash
export RPC=https://atlantic.dplabs-internal.com
export MANDATE=0x8E5F17Ff345921A751774EeF393452A13699f2fc
export USDC=0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb

export OWNER_PRIVATE_KEY=0x...
export OWNER=$(cast wallet address --private-key $OWNER_PRIVATE_KEY)

export GUARDIAN_PRIVATE_KEY=0x...   # if guardian is configured at deploy
export GUARDIAN=$(cast wallet address --private-key $GUARDIAN_PRIVATE_KEY)

export TREASURY=0x...               # cold wallet / multisig — finalize + setRecovery target
export TO=$OWNER                    # typical withdraw recipient
```

**PowerShell**

```powershell
$env:RPC = "https://atlantic.dplabs-internal.com"
$env:MANDATE = "0x8E5F17Ff345921A751774EeF393452A13699f2fc"
$env:USDC = "0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb"

$env:OWNER_PRIVATE_KEY = "0x..."
$env:OWNER = cast wallet address --private-key $env:OWNER_PRIVATE_KEY

$env:GUARDIAN_PRIVATE_KEY = "0x..."
$env:GUARDIAN = cast wallet address --private-key $env:GUARDIAN_PRIVATE_KEY

$env:TREASURY = "0x..."
$env:TO = $env:OWNER
```

### USDC amounts (6 decimals)

All `withdraw()` amounts are **raw USDC** (`uint256`). Multiply human USDC by `1_000_000`.

| Human | Raw (`uint256`) | Example use |
|-------|-----------------|-------------|
| 50 USDC | `50_000_000` | Partial owner withdraw |
| 100 USDC | `100_000_000` | Full demo mandate balance |

**Convert:** `raw = human_usdc * 1_000_000`

---

## Freeze (Kill Switch)

<a id="freeze"></a>

### Overview

Instantly blocks all agent `spend()` calls. Callable by **owner or guardian** (`unfreeze()` is owner-only).

**Signature:** `freeze()` · no args

### Command — owner

```bash
cast send $MANDATE "freeze()" \
  --private-key $OWNER_PRIVATE_KEY \
  --rpc-url $RPC
```

### Command — guardian

Replace `$OWNER_PRIVATE_KEY` with `$GUARDIAN_PRIVATE_KEY` when freezing as guardian:

```bash
cast send $MANDATE "freeze()" \
  --private-key $GUARDIAN_PRIVATE_KEY \
  --rpc-url $RPC
```

### Post-freeze verification

```bash
cast call $MANDATE "frozen()(bool)" --rpc-url $RPC
# must return: true
```

Explorer: `https://atlantic.pharosscan.xyz/tx/<transactionHash>`

### Error handling

| Error | Cause | Fix |
|-------|-------|-----|
| `Not authorized` | Caller is not owner or guardian | Use `$OWNER_PRIVATE_KEY` or `$GUARDIAN_PRIVATE_KEY` |

---

## Unfreeze

<a id="unfreeze"></a>

Owner only. Guardian cannot unfreeze.

```bash
cast send $MANDATE "unfreeze()" \
  --private-key $OWNER_PRIVATE_KEY \
  --rpc-url $RPC

cast call $MANDATE "frozen()(bool)" --rpc-url $RPC
# must return: false
```

---

## Withdraw

<a id="withdraw"></a>

### Overview

Owner withdraws USDC anytime (partial or full). Works while mandate is active or expired (unless already `finalized()`).

**Signature:** `withdraw(address,uint256)` · args: `to`, `amount` (raw USDC)

### Command

```bash
# Withdraw 50 USDC to $TO
cast send $MANDATE "withdraw(address,uint256)" $TO 50000000 \
  --private-key $OWNER_PRIVATE_KEY \
  --rpc-url $RPC
```

### Parameters

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `$MANDATE` | address | Yes | AgentMandate contract |
| `$TO` | address | Yes | Recipient (often `$OWNER` or `$TREASURY`) |
| `50000000` | uint256 | Yes | Raw USDC — **50 USDC × 1_000_000** |
| `$OWNER_PRIVATE_KEY` | hex | Yes | Owner only |

Check balance before withdraw:

```bash
cast call $USDC "balanceOf(address)(uint256)" $MANDATE --rpc-url $RPC
```

### Error handling

| Error | Cause | Fix |
|-------|-------|-----|
| `Not owner` | Non-owner key | Use `$OWNER_PRIVATE_KEY` |
| `ERC20: transfer amount exceeds balance` | Amount > mandate USDC | Lower amount or check `balanceOf` |
| `Finalized` / empty balance | Mandate already swept | Query `finalized()`; use `MandateFinalized` logs |

---

## Set Recovery Address

<a id="set-recovery"></a>

### Overview

Sets the treasury/multisig that can `finalizeExpiredMandate()` after expiry if the owner is unresponsive. Owner-only.

**Signature:** `setRecovery(address)` · arg: `_recovery`

### Command

```bash
cast send $MANDATE "setRecovery(address)" $TREASURY \
  --private-key $OWNER_PRIVATE_KEY \
  --rpc-url $RPC
```

### Post-set verification

```bash
cast call $MANDATE "recovery()(address)" --rpc-url $RPC
# must return: $TREASURY
```

**Event:** `RecoveryUpdated(address)` · topic0: `0x57ac25e91f5c44c5dc4ffd6a4451c62c5e8fa8788052ecb1cb716f4d8bd706f3`

```bash
cast logs --rpc-url $RPC --address $MANDATE --from-block 0 \
  "RecoveryUpdated(address)"

cast logs --rpc-url $RPC --address $MANDATE --from-block 0 \
  0x57ac25e91f5c44c5dc4ffd6a4451c62c5e8fa8788052ecb1cb716f4d8bd706f3
```

### Error handling

| Error | Cause | Fix |
|-------|-------|-----|
| `Not owner` | Wrong private key | Use `$OWNER_PRIVATE_KEY` |

---

## Finalize Expired Mandate

<a id="finalize-expired"></a>

### Overview

After `mandate.expiry`, sweeps all remaining USDC to a safe address. Callable by **owner, guardian, or recovery**. Recovery path when the owner is unavailable.

**Signature:** `finalizeExpiredMandate(address)` · arg: `to` (not `address(0)`)

### Step 1 — confirm expired

```bash
cast call $MANDATE "mandate()(address,uint256,uint256,uint64,bool)" --rpc-url $RPC
```

| Tuple index | Field | Type | Notes |
|-------------|-------|------|-------|
| 0 | `agentKey` | address | Session key |
| 1 | `perTxMax` | uint256 | Raw USDC |
| 2 | `dailyCap` | uint256 | Raw USDC |
| 3 | **`expiry`** | **uint64** | **Unix timestamp — must be in the past** |
| 4 | `requireKyc` | bool | KYC gate flag |

```bash
# expiry is field 4 (index 3); compare to current unix time
date +%s   # current timestamp — must exceed mandate expiry
```

### Step 2 — confirm not finalized

```bash
cast call $MANDATE "finalized()(bool)" --rpc-url $RPC
# must return: false
```

### Step 3 — sweep

> **CAUTION — arbitrary sweep destination:** `finalizeExpiredMandate(to)` accepts any non-zero `to`. Guardian and recovery roles are **authorization keys**, not enforced destination addresses. A compromised guardian/recovery key can sweep the full balance to any address. Secure these keys with multisig; prefer owner `withdraw()` while the owner is available.

Use the key matching the caller role (owner, guardian, or recovery):

```bash
cast send $MANDATE "finalizeExpiredMandate(address)" $TREASURY \
  --private-key $GUARDIAN_PRIVATE_KEY \
  --rpc-url $RPC
```

### Post-finalize verification

```bash
cast call $MANDATE "finalized()(bool)" --rpc-url $RPC
# must return: true

cast call $USDC "balanceOf(address)(uint256)" $MANDATE --rpc-url $RPC
# should return: 0
```

**Event:** `MandateFinalized(address,uint256,address)` · topic0: `0x5a0b99ba65ef2f43443aaf0aff4672a7f5c76edf518649e6cd4a3dba69de547e`

### Error handling

| Error | Cause | Fix |
|-------|-------|-----|
| `Mandate not expired` | `block.timestamp ≤ expiry` | Wait or owner uses `withdraw()` |
| `Already finalized` | Already swept | Check `finalized()` and event logs |
| `Not authorized` | Wrong caller | Owner, guardian, or recovery key only |
| `Invalid recipient` | `to == address(0)` | Use valid `$TREASURY` |

> **Agent guidelines**
> 1. Verify expiry passed (`date +%s` > mandate expiry) and `finalized() == false`
> 2. Prefer owner `withdraw()` while owner is available
> 3. After success: `finalized() == true` and mandate USDC balance `0`
> 4. Explorer: `https://atlantic.pharosscan.xyz/tx/<hash>`

---

## Rotate Agent Key

<a id="rotate"></a>

### Overview

Replaces the agent session key via `setMandate` with a new `agentKey`. Only the new key can `spend()`.

**Signature:** `setMandate(address,uint256,uint256,uint64,bool)`

### Command

```bash
export NEW_AGENT=0x...                              # new session key address
export NEW_AGENT_PRIVATE_KEY=0x...                  # held by agent only
export PER_TX=10000000                              # 10 USDC per tx (raw)
export DAILY=25000000                               # 25 USDC daily cap (raw)
export EXPIRY=$(($(date +%s) + 604800))             # 7 days from now (bash)
export REQUIRE_KYC=false                            # true = gate allowlist required
```

PowerShell for `EXPIRY`: `$env:EXPIRY = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() + 604800`

```bash
cast send $MANDATE \
  "setMandate(address,uint256,uint256,uint64,bool)" \
  $NEW_AGENT $PER_TX $DAILY $EXPIRY $REQUIRE_KYC \
  --private-key $OWNER_PRIVATE_KEY \
  --rpc-url $RPC
```

### Parameters

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `$NEW_AGENT` | address | Yes | New session key — replaces old agent |
| `$PER_TX` | uint256 | Yes | Per-tx max — raw USDC (e.g. `10000000` = 10 USDC) |
| `$DAILY` | uint256 | Yes | Daily cap — raw USDC (e.g. `25000000` = 25 USDC) |
| `$EXPIRY` | uint64 | Yes | Unix expiry timestamp |
| `$REQUIRE_KYC` | bool | Yes | `true` requires `$GATE` allowlist on recipients |

### Verification

```bash
cast call $MANDATE "mandate()(address,uint256,uint256,uint64,bool)" --rpc-url $RPC
# field 0 (agentKey) must equal $NEW_AGENT
```

Old `$AGENT_PRIVATE_KEY` can no longer call `spend()`.
