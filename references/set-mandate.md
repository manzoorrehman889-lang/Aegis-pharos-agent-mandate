# Set Mandate Operation Instructions

> **Network**: Atlantic testnet · `assets/networks.json` → `atlantic.rpcUrl`  
> **Private key**: Owner operations use `--private-key $OWNER_PRIVATE_KEY`  
> **USDC decimals**: 6 — multiply human USDC by `1_000_000` for raw `uint256` args  
> **Demo USDC:** `0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb` (MockUSDC) — owner-minted hackathon token, not Circle/mainnet USDC

---

## Environment

**Bash / Git Bash / WSL**

```bash
export RPC=https://atlantic.dplabs-internal.com
export MANDATE=0x8E5F17Ff345921A751774EeF393452A13699f2fc
export GATE=0x4641Db9B566E8424A4D47553De9DbC3795abA5eb
export USDC=0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb

export OWNER_PRIVATE_KEY=0x...
export OWNER=$(cast wallet address --private-key $OWNER_PRIVATE_KEY)
export AGENT_PRIVATE_KEY=0x...
export AGENT=$(cast wallet address --private-key $AGENT_PRIVATE_KEY)
export VENDOR=0x70997970C51812dc3A010C7d01b50e0d17dc79C8   # demo payee

export EXPIRY_UNIX=$(($(date +%s) + 604800))   # 7 days from now
```

**PowerShell**

```powershell
$env:RPC = "https://atlantic.dplabs-internal.com"
$env:MANDATE = "0x8E5F17Ff345921A751774EeF393452A13699f2fc"
$env:GATE = "0x4641Db9B566E8424A4D47553De9DbC3795abA5eb"
$env:USDC = "0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb"

$env:OWNER_PRIVATE_KEY = "0x..."
$env:OWNER = cast wallet address --private-key $env:OWNER_PRIVATE_KEY
$env:AGENT_PRIVATE_KEY = "0x..."
$env:AGENT = cast wallet address --private-key $env:AGENT_PRIVATE_KEY
$env:VENDOR = "0x70997970C51812dc3A010C7d01b50e0d17dc79C8"

$env:EXPIRY_UNIX = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() + 604800
```

### USDC amounts (6 decimals)

| Human | Raw (`uint256`) | Used in |
|-------|-----------------|---------|
| 10 USDC | `10_000_000` | Default `perTxMax` |
| 25 USDC | `25_000_000` | Default `dailyCap` (24-hour spend window) |
| 100 USDC | `100_000_000` | Typical `deposit()` |

**Convert:** `raw = human_usdc * 1_000_000`

---

## Set Mandate

### Overview

Configures the agent session key and spending policy: per-transaction max, 24-hour spend window limit, expiry timestamp, and optional KYC requirement.

**Signature:** `setMandate(address,uint256,uint256,uint64,bool)` · owner only

### Pre-flight checks

```bash
# EXPIRY must be in the future (silent footgun if past — tx succeeds but spends revert immediately)
node -e "const e=+process.env.EXPIRY_UNIX; const now=Math.floor(Date.now()/1000); if(!e||e<=now){console.error('EXPIRY_UNIX must be in the future');process.exit(1)} console.log('OK expiry',e)"

# perTxMax ≤ dailyCap (recommended — contract does not enforce)
# perTxMax=10000000 dailyCap=25000000 → 10 USDC/tx, 25 USDC/day
```

### Command

```bash
cast send $MANDATE \
  "setMandate(address,uint256,uint256,uint64,bool)" \
  $AGENT 10000000 25000000 $EXPIRY_UNIX false \
  --private-key $OWNER_PRIVATE_KEY \
  --rpc-url $RPC
```

### Parameters

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `$MANDATE` | address | Yes | AgentMandate contract address |
| `$AGENT` | address | Yes | Session key — must match `$AGENT_PRIVATE_KEY` |
| `10000000` | uint256 | Yes | Per-tx max — raw USDC (**10 USDC**) |
| `25000000` | uint256 | Yes | Daily cap — raw USDC (**25 USDC**) |
| `$EXPIRY_UNIX` | uint64 | Yes | Unix timestamp — agent cannot spend after this |
| `false` | bool | Yes | `requireKyc` — if `true`, recipient must pass `$GATE` |

### Output parsing

| Field | Description |
|-------|-------------|
| `status` | `1` = success |
| `transactionHash` | `https://atlantic.pharosscan.xyz/tx/<hash>` |

### Post-op verification

```bash
cast call $MANDATE "mandate()(address,uint256,uint256,uint64,bool)" --rpc-url $RPC
# confirm agentKey == $AGENT, perTxMax, dailyCap, expiry == $EXPIRY_UNIX, requireKyc
```

### Error handling

| Error / condition | Cause | Fix |
|-------------------|-------|-----|
| `Not owner` | Wrong private key | Use `$OWNER_PRIVATE_KEY` |
| `Finalized` (on later spends) | Mandate already swept | Deploy a new mandate |
| `perTxMax > dailyCap` | Invalid policy | Contract reverts `dailyCap must be >= perTxMax` |
| `expiry` in past | `$EXPIRY_UNIX` ≤ current unix time (not reverted on-chain) | Recalculate: bash `export EXPIRY_UNIX=$(($(date +%s) + 604800))` or PowerShell `$env:EXPIRY_UNIX = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() + 604800` |
| Agent mismatch | `$AGENT` ≠ key derived from `$AGENT_PRIVATE_KEY` | `cast wallet address --private-key $AGENT_PRIVATE_KEY` |

> **Agent guidelines**
> 1. Complete Write Operation Pre-checks (see SKILL.md)
> 2. Convert human USDC: multiply by `1_000_000`
> 3. Confirm `$EXPIRY_UNIX` is in the future via the node pre-flight check **before** broadcasting
> 4. After success: read back `mandate()` and show explorer tx link

---

## Allowlist Target

<a id="allowlist"></a>

### Overview

Adds or removes a recipient the agent may pay via `spend()`.

**Signature:** `setAllowedTarget(address,bool)` · owner only

### Command

```bash
cast send $MANDATE "setAllowedTarget(address,bool)" $VENDOR true \
  --private-key $OWNER_PRIVATE_KEY --rpc-url $RPC
```

### Parameters

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `$VENDOR` | address | Yes | Recipient to allowlist — must not be `0x000…000` |
| `true` | bool | Yes | `true` to allow, `false` to revoke |

### Post-op verification

```bash
cast call $MANDATE "allowedTarget(address)(bool)" $VENDOR --rpc-url $RPC
# must return: true
```

### Error handling

| Error / condition | Cause | Fix |
|-------------------|-------|-----|
| `Not owner` | Wrong private key | Use `$OWNER_PRIVATE_KEY` |
| Zero address vendor | `$VENDOR` is `0x000…000` | Use a valid recipient address |

---

## KYC Requirement

<a id="kyc"></a>

### Overview

When `requireKyc=true` in `setMandate`, every `spend()` recipient must pass **both**:

1. **Mandate allowlist** — `setAllowedTarget(vendor, true)` on `$MANDATE`
2. **Gate allowlist** — `setAllowed(vendor, true)` on `$GATE`

Both are **required** when KYC mode is enabled — not optional.

`$GATE` and `$MANDATE` have **separate owners** (each `Ownable`). If the same wallet deployed both, one `$OWNER_PRIVATE_KEY` works for both; otherwise use the key for each contract's owner.

### Enable KYC on mandate

```bash
cast send $MANDATE \
  "setMandate(address,uint256,uint256,uint64,bool)" \
  $AGENT 10000000 25000000 $EXPIRY_UNIX true \
  --private-key $OWNER_PRIVATE_KEY --rpc-url $RPC
```

### Allowlist vendor on ComplianceGate

```bash
cast send $GATE "setAllowed(address,bool)" $VENDOR true \
  --private-key $OWNER_PRIVATE_KEY --rpc-url $RPC
```

### Allowlist vendor on mandate (still required)

```bash
cast send $MANDATE "setAllowedTarget(address,bool)" $VENDOR true \
  --private-key $OWNER_PRIVATE_KEY --rpc-url $RPC
```

### Verification

```bash
cast call $MANDATE "allowedTarget(address)(bool)" $VENDOR --rpc-url $RPC
# must return: true

cast call $GATE "isAllowed(address)(bool)" $VENDOR --rpc-url $RPC
# must return: true
```

---

## Deposit USDC

<a id="deposit"></a>

### Overview

Funds the mandate with USDC. **Approve first**, then `deposit()`.

**Signatures:** `approve(address,uint256)` on `$USDC` · `deposit(uint256)` on `$MANDATE`

### Command

**Bash / Git Bash / WSL**

```bash
export DEPOSIT_RAW=100000000
export CURRENT_ALLOWANCE=$(cast call $USDC "allowance(address,address)(uint256)" $OWNER $MANDATE --rpc-url $RPC)
if [ "$CURRENT_ALLOWANCE" -lt "$DEPOSIT_RAW" ]; then
  cast send $USDC "approve(address,uint256)" $MANDATE $DEPOSIT_RAW \
    --private-key $OWNER_PRIVATE_KEY --rpc-url $RPC
fi

# deposit 100 USDC
cast send $MANDATE "deposit(uint256)" $DEPOSIT_RAW \
  --private-key $OWNER_PRIVATE_KEY --rpc-url $RPC
```

**PowerShell**

```powershell
$env:DEPOSIT_RAW = "100000000"
$env:CURRENT_ALLOWANCE = cast call $env:USDC "allowance(address,address)(uint256)" $env:OWNER $env:MANDATE --rpc-url $env:RPC
if ([decimal]$env:CURRENT_ALLOWANCE -lt [decimal]$env:DEPOSIT_RAW) {
  cast send $env:USDC "approve(address,uint256)" $env:MANDATE $env:DEPOSIT_RAW `
    --private-key $env:OWNER_PRIVATE_KEY --rpc-url $env:RPC
}

cast send $env:MANDATE "deposit(uint256)" $env:DEPOSIT_RAW `
  --private-key $env:OWNER_PRIVATE_KEY --rpc-url $env:RPC
```

### Parameters

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `$USDC` | address | Yes | Atlantic USDC — `0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb` |
| `$MANDATE` | address | Yes | Receives the deposit |
| `100000000` | uint256 | Yes | Raw USDC — **100 USDC × 1_000_000** |

### Post-op verification

```bash
cast call $USDC "balanceOf(address)(uint256)" $MANDATE --rpc-url $RPC
# divide by 1e6 for human USDC
```

### Error handling

| Error | Cause | Fix |
|-------|-------|-----|
| `ERC20: insufficient allowance` | Missing approve | Run approve before deposit |
| `insufficient funds` | Owner lacks USDC | `cast call $USDC "balanceOf(address)(uint256)" $OWNER --rpc-url $RPC` |
| `$USDC` unset | Env var missing | `export USDC=0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb` |

---

## Read Mandate State

<a id="read-mandate"></a>

### Command

```bash
cast call $MANDATE "mandate()(address,uint256,uint256,uint64,bool)" --rpc-url $RPC
```

### Return fields

| Position | Field | Type | Description |
|----------|-------|------|-------------|
| 0 | `agentKey` | address | Current session key |
| 1 | `perTxMax` | uint256 | Raw USDC — divide by `1e6` |
| 2 | `dailyCap` | uint256 | Raw USDC — divide by `1e6` |
| 3 | `expiry` | uint64 | Unix timestamp — compare to `date +%s` |
| 4 | `requireKyc` | bool | If `true`, gate allowlist is active |

Also useful:

```bash
cast call $MANDATE "remainingToday()(uint256)" --rpc-url $RPC
cast call $MANDATE "frozen()(bool)" --rpc-url $RPC
cast call $MANDATE "finalized()(bool)" --rpc-url $RPC
```

### Contract configuration getters

Configuration queries (verify deployed wiring):

- **Query USDC token:** `cast call $MANDATE "token()(address)" --rpc-url $RPC`
- **Query Compliance Gate:** `cast call $MANDATE "gate()(address)" --rpc-url $RPC`
- **Query allowlist target:** `cast call $MANDATE "allowedTarget(address)(bool)" $VENDOR --rpc-url $RPC`

| Getter | Command | Returns |
|--------|---------|---------|
| `token()` | `cast call $MANDATE "token()(address)" --rpc-url $RPC` | USDC contract address |
| `gate()` | `cast call $MANDATE "gate()(address)" --rpc-url $RPC` | ComplianceGate address |
| `allowedTarget(addr)` | `cast call $MANDATE "allowedTarget(address)(bool)" $VENDOR --rpc-url $RPC` | `true` / `false` |
| `windowStart()` | `cast call $MANDATE "windowStart()(uint256)" --rpc-url $RPC` | Unix timestamp of current 24h window |
| `windowSpent()` | `cast call $MANDATE "windowSpent()(uint256)" --rpc-url $RPC` | Raw USDC (see stale-state warning in `audit.md`) |
