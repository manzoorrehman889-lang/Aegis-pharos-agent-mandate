# Audit Operation Instructions

> **Network**: Atlantic testnet · `assets/networks.json` → `atlantic.rpcUrl`

---

## Environment

**Bash / Git Bash / WSL**

```bash
export RPC=https://atlantic.dplabs-internal.com
export MANDATE=0x8E5F17Ff345921A751774EeF393452A13699f2fc
export USDC=0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb
export AGENT=0x2f4fdf05c036e42eFd42385AA211ba1AFC5Fcc12   # optional — filter logs by agent
```

**PowerShell**

```powershell
$env:RPC = "https://atlantic.dplabs-internal.com"
$env:MANDATE = "0x8E5F17Ff345921A751774EeF393452A13699f2fc"
$env:USDC = "0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb"
$env:AGENT = "0x2f4fdf05c036e42eFd42385AA211ba1AFC5Fcc12"
```

**USDC raw units:** `remainingToday()`, `windowSpent()`, and event `value` / `amount` fields are raw — **divide by `1_000_000`** for human USDC.

---

## Remaining Daily Budget

### Command

```bash
cast call $MANDATE "remainingToday()(uint256)" --rpc-url $RPC
```

| Output | Meaning |
|--------|---------|
| `uint256` | Raw USDC the agent can still spend in the current 24-hour spend window |

Example: `17000000` → **17 USDC** remaining.

---

## Mandate Status

### Commands

```bash
cast call $MANDATE "mandate()(address,uint256,uint256,uint64,bool)" --rpc-url $RPC
cast call $MANDATE "frozen()(bool)" --rpc-url $RPC
cast call $MANDATE "finalized()(bool)" --rpc-url $RPC
cast call $MANDATE "windowSpent()(uint256)" --rpc-url $RPC
```

### `mandate()` return fields

Tuple order: `(address, uint256, uint256, uint64, bool)`

| Index | Field | Type | Description |
|-------|-------|------|-------------|
| 0 | `agentKey` | address | Session key allowed to call `spend()` |
| 1 | `perTxMax` | uint256 | Max per transaction — **raw USDC** |
| 2 | `dailyCap` | uint256 | 24-hour spend window limit — **raw USDC** |
| 3 | `expiry` | uint64 | Unix timestamp — agent cannot spend after this |
| 4 | `requireKyc` | bool | If `true`, recipient must pass `$GATE` allowlist |

### Other status fields

| Call | Returns | Notes |
|------|---------|-------|
| `frozen()` | `bool` | `true` = kill-switch active; all spends revert `Frozen` |
| `finalized()` | `bool` | `true` = post-expiry sweep done; mandate closed |
| `windowSpent()` | `uint256` | Raw USDC in current 24-hour window — divide by `1e6` (see warning below) |

> **WARNING — `windowSpent()` can be stale:** `windowSpent()` returns the raw state variable and can be stale if no transactions have been executed in the current 24h period. If `block.timestamp >= windowStart + 1 days`, the actual spend is **0**. **`remainingToday()` accounts for this** (returns full `dailyCap` when the window has elapsed). For accurate "spent today", prefer `dailyCap - remainingToday()` or check `windowStart()` against current time.

Before concluding a mandate is inactive, check **`finalized()`** — a mandate with no recent logs may still be open (unfunded or never spent).

---

## Query Executed Events

<a id="events-executed"></a>

**Signature:** `Executed(address,address,uint256,bytes)`  
**Topic0:** `0xa1dc87642580cbea25e2fe763fc2c9b89e791e9385f216a20ceb3fcb033e267d`  
**Indexed:** `agent`, `target`

### Command

```bash
cast logs --rpc-url $RPC --address $MANDATE --from-block 0 \
  "Executed(address,address,uint256,bytes)"

# By topic0 hash (when RPC lacks ABI-decoded filtering)
cast logs --rpc-url $RPC --address $MANDATE --from-block 0 \
  0xa1dc87642580cbea25e2fe763fc2c9b89e791e9385f216a20ceb3fcb033e267d

# Filter by agent (topic1)
# Bash: $(cast to-uint256 $AGENT)  ·  PowerShell: $(cast to-uint256 $env:AGENT)
cast logs --rpc-url $RPC --address $MANDATE --from-block 0 \
  0xa1dc87642580cbea25e2fe763fc2c9b89e791e9385f216a20ceb3fcb033e267d \
  $(cast to-uint256 $AGENT)
```

### Output parsing

| Field | Description |
|-------|-------------|
| `topics[1]` | Agent key (indexed) |
| `topics[2]` | Target recipient (indexed) |
| `data` | `value` in raw USDC + `bytes data` payload (always empty `0x` — mandate executes simple ERC20 transfers, not arbitrary call payloads) |

Explorer link per log tx: `https://atlantic.pharosscan.xyz/tx/<transactionHash>`

---

## Failed spends (revert reasons)

Failed spends revert on-chain. The revert reason on [PharosScan](https://atlantic.pharosscan.xyz) is the audit trail for denials — reverted txs roll back event logs.

<a id="events-denied"></a>

### Failed spend audit (revert reason)

Failed spends revert with custom error `Denied_(string)` (e.g. `Exceeds per-tx limit`, `Frozen`). Open the failed spend tx on PharosScan and read the revert reason — this is the durable audit trail. Reverted txs do not persist logs on-chain.

---

## Query MandateFinalized Events

<a id="events-finalized"></a>

**Signature:** `MandateFinalized(address,uint256,address)`  
**Topic0:** `0x5a0b99ba65ef2f43443aaf0aff4672a7f5c76edf518649e6cd4a3dba69de547e`  
**Indexed:** `to`, `by`

### Command

```bash
cast logs --rpc-url $RPC --address $MANDATE --from-block 0 \
  "MandateFinalized(address,uint256,address)"

cast logs --rpc-url $RPC --address $MANDATE --from-block 0 \
  0x5a0b99ba65ef2f43443aaf0aff4672a7f5c76edf518649e6cd4a3dba69de547e
```

### Output parsing

| Field | Description |
|-------|-------------|
| `topics[1]` | Treasury recipient `to` (indexed) |
| `topics[2]` | Caller `by` — owner, guardian, or recovery (indexed) |
| `data` | `amount` swept in raw USDC |

Post-expiry recovery sweeps. After this event, `finalized()` returns `true`.

---

## Troubleshooting

| Symptom | Cause | Fix |
|---------|-------|-----|
| `cast logs` returns empty | Missing `--from-block 0` | Add `--from-block 0` — default range may skip older events |
| `cast logs` returns empty | Wrong `$MANDATE` | Confirm address matches deployed AgentMandate |
| Revert reason not visible | Spend tx reverted | Open failed tx on pharosscan for `Denied_` revert string |
| No `Executed` but mandate active | Zero USDC balance or no spends yet | Check `cast call $USDC "balanceOf(address)(uint256)" $MANDATE` |
| Mandate appears idle | Not finalized | Call `finalized()` — `false` means mandate may still accept deposits/spends |

> **Agent guidelines**
> 1. Divide all raw USDC uint256 values by `1_000_000` before reporting to the user
> 2. Link each on-chain tx: `https://atlantic.pharosscan.xyz/tx/<hash>`
> 3. Read status (`frozen`, `finalized`, `mandate`) before interpreting empty event logs
> 4. Combine `Executed` logs + `remainingToday()` for a spend report
