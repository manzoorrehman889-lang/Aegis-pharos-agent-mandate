# Agent Spend Operation Instructions

> **Network**: Atlantic testnet · `assets/networks.json` → `atlantic.rpcUrl`  
> **Private key**: Agent spends use `--private-key $AGENT_PRIVATE_KEY` — **never** `$OWNER_PRIVATE_KEY`

---

## Environment

**Bash / Git Bash / WSL**

```bash
export RPC=https://atlantic.dplabs-internal.com
export AGENT_PRIVATE_KEY=0x...   # session key — spend only
export AGENT=$(cast wallet address --private-key $AGENT_PRIVATE_KEY)

# Atlantic (verified live deployment)
export MANDATE=0x8E5F17Ff345921A751774EeF393452A13699f2fc
export GATE=0x4641Db9B566E8424A4D47553De9DbC3795abA5eb
export VENDOR=0x70997970C51812dc3A010C7d01b50e0d17dc79C8   # allowlisted demo payee
```

**PowerShell**

```powershell
$env:RPC = "https://atlantic.dplabs-internal.com"
$env:AGENT_PRIVATE_KEY = "0x..."
$env:AGENT = cast wallet address --private-key $env:AGENT_PRIVATE_KEY

$env:MANDATE = "0x8E5F17Ff345921A751774EeF393452A13699f2fc"
$env:GATE = "0x4641Db9B566E8424A4D47553De9DbC3795abA5eb"
$env:VENDOR = "0x70997970C51812dc3A010C7d01b50e0d17dc79C8"
```

### USDC amounts (6 decimals)

All `spend()` amounts are **raw USDC** (`uint256`). Multiply human USDC by `1_000_000`.

| Human | Raw (`uint256`) | Example use |
|-------|-----------------|-------------|
| 1 USDC | `1_000_000` | Minimum unit |
| 8 USDC | `8_000_000` | Typical demo spend |
| 10 USDC | `10_000_000` | Default per-tx max |
| 25 USDC | `25_000_000` | Default 24-hour spend window limit |

**Convert:** `raw = human_usdc * 1_000_000` · **Display:** `human = raw / 1_000_000`

`remainingToday()` returns raw units — divide by `1e6` before showing the user.

---

## Agent Spend

### Overview

The agent pays an allowlisted vendor from mandate USDC balance. Policy is enforced on-chain before transfer. Success emits `Executed`; failures revert with a readable reason (see error table).

**Signature:** `spend(address,uint256)` · args: `target`, `value` (raw USDC)

### Pre-spend checks

**Bash / Git Bash / WSL**

```bash
# Policy headroom (raw USDC — divide by 1e6 for display)
cast call $MANDATE "remainingToday()(uint256)" --rpc-url $RPC

# Mandate allowlist
cast call $MANDATE "allowedTarget(address)(bool)" $VENDOR --rpc-url $RPC

# Kill-switch / expiry state
cast call $MANDATE "frozen()(bool)" --rpc-url $RPC
cast call $MANDATE "mandate()(address,uint256,uint256,uint64,bool)" --rpc-url $RPC
# → agentKey must match $AGENT; amount ≤ perTxMax; block.timestamp ≤ expiry

export IS_FINALIZED=$(cast call $MANDATE "finalized()(bool)" --rpc-url $RPC)
if [ "$IS_FINALIZED" = "true" ]; then echo "Mandate is finalized. Aborting."; exit 1; fi
```

**PowerShell**

```powershell
cast call $env:MANDATE "remainingToday()(uint256)" --rpc-url $env:RPC
cast call $env:MANDATE "allowedTarget(address)(bool)" $env:VENDOR --rpc-url $env:RPC
cast call $env:MANDATE "frozen()(bool)" --rpc-url $env:RPC
cast call $env:MANDATE "mandate()(address,uint256,uint256,uint64,bool)" --rpc-url $env:RPC

$env:IS_FINALIZED = cast call $env:MANDATE "finalized()(bool)" --rpc-url $env:RPC
if ($env:IS_FINALIZED -eq "true") { Write-Error "Mandate is finalized. Aborting."; exit 1 }
```

Confirm: `amount ≤ min(remainingToday, perTxMax)` and `allowedTarget(vendor) == true`.

### Command — standard (requireKyc = false)

```bash
# Pay vendor 8 USDC
cast send $MANDATE "spend(address,uint256)" $VENDOR 8000000 \
  --private-key $AGENT_PRIVATE_KEY \
  --rpc-url $RPC
```

### Command — KYC mode (requireKyc = true)

When `setMandate(..., requireKyc=true)`, the vendor must pass **both** allowlists:

```bash
# Pre-check: mandate allowlist + ComplianceGate
cast call $MANDATE "allowedTarget(address)(bool)" $VENDOR --rpc-url $RPC
cast call $GATE "isAllowed(address)(bool)" $VENDOR --rpc-url $RPC
# both must return true — if gate false, agent MUST NOT use owner key; escalate to human:
node -e "console.error('ALERT: Counterparty not KYC allowlisted. Owner action required: setAllowed on GATE.'); process.exit(1)"

cast send $MANDATE "spend(address,uint256)" $VENDOR 8000000 \
  --private-key $AGENT_PRIVATE_KEY \
  --rpc-url $RPC
```

### Parameters

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `$MANDATE` | address | Yes | AgentMandate contract |
| `$VENDOR` | address | Yes | Allowlisted recipient (`allowedTarget == true`) |
| `8000000` | uint256 | Yes | Raw USDC — `8 USDC × 1_000_000` |
| `$AGENT_PRIVATE_KEY` | hex | Yes | Must derive to `mandate().agentKey` |

### Output parsing

| Field | Description |
|-------|-------------|
| `status` | `1` = success — confirm `Executed` event (see below) |
| `transactionHash` | Explorer: `https://atlantic.pharosscan.xyz/tx/<hash>` |

### Post-spend — query `Executed` events

Topic0: `0xa1dc87642580cbea25e2fe763fc2c9b89e791e9385f216a20ceb3fcb033e267d`  
Signature: `Executed(address,address,uint256,bytes)` · indexed: `agent`, `target`

```bash
# All successful spends on this mandate
cast logs --rpc-url $RPC --address $MANDATE --from-block 0 \
  "Executed(address,address,uint256,bytes)"

# Same filter by topic0 hash
cast logs --rpc-url $RPC --address $MANDATE --from-block 0 \
  0xa1dc87642580cbea25e2fe763fc2c9b89e791e9385f216a20ceb3fcb033e267d

# Filter to this agent (topic1 = padded address)
# Bash: $(cast to-uint256 $AGENT)  ·  PowerShell: $(cast to-uint256 $env:AGENT)
cast logs --rpc-url $RPC --address $MANDATE --from-block 0 \
  0xa1dc87642580cbea25e2fe763fc2c9b89e791e9385f216a20ceb3fcb033e267d \
  $(cast to-uint256 $AGENT)
```

`data` holds `value` in raw USDC — divide by `1e6` for human amount. The trailing `bytes` field in `Executed(..., bytes)` is always empty (`0x`) because `spend()` performs a simple ERC20 transfer, not arbitrary execution. Show the user the explorer tx link from `cast send` output.

### Debug failed spends

Failed spends show readable revert reasons on [PharosScan](https://atlantic.pharosscan.xyz). Reverted txs roll back event logs — use the failed tx page, not `cast logs` for denials.

Policy test spends that revert on-chain still consume gas; use `--gas-limit 500000` if the RPC rejects low gas on reverts.

### Error handling

| Error | Cause | Suggested action |
|-------|-------|------------------|
| `Not agent key` | Used owner key | Switch to `$AGENT_PRIVATE_KEY` |
| `Frozen` | Kill-switch active | Owner must `unfreeze()` |
| `Finalized` | Post-expiry sweep done | Mandate closed |
| `Mandate expired` | Past `expiry` | Owner renews via `setMandate` or `finalizeExpiredMandate` |
| `Target not allowed` | Not on mandate allowlist | Alert owner — agent cannot fix; owner runs `setAllowedTarget(vendor, true)` |
| `Exceeds per-tx limit` | Amount > `perTxMax` | Lower amount or owner raises cap |
| `Exceeds daily limit` | Rolling 24h cap hit | `remainingToday()` then wait for window reset |
| `Counterparty not KYC'd` | `requireKyc` and gate miss | Alert owner — agent cannot fix; owner runs `setAllowed(vendor, true)` on `$GATE` |

> **Agent guidelines**
> 1. Always use `$AGENT_PRIVATE_KEY` for `spend()` — **never load `$OWNER_PRIVATE_KEY` in agent runtime**
> 2. Run pre-spend checks before every spend
> 3. On success: explorer tx link + `Executed` log query
> 4. On revert: explorer failed-tx link + reason from table

---

## Check Remaining Daily Budget

```bash
cast call $MANDATE "remainingToday()(uint256)" --rpc-url $RPC
# raw result ÷ 1_000_000 = USDC left today
```
