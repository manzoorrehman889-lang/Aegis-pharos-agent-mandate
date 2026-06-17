# Deploy Operation Instructions

> **Network**: Atlantic testnet · `assets/networks.json` → `atlantic.rpcUrl`  
> **Private key**: Pass explicitly via `--private-key $OWNER_PRIVATE_KEY`. Foundry does **not** read env automatically.

---

## Environment

Set these before `forge script` — missing vars cause silent failures or reverts:

**Bash / Git Bash / WSL**

```bash
export RPC=https://atlantic.dplabs-internal.com
export OWNER_PRIVATE_KEY=0x...
export OWNER=$(cast wallet address --private-key $OWNER_PRIVATE_KEY)

export USDC_ADDRESS=0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb   # demo MockUSDC
export GUARDIAN_ADDRESS=0x0000000000000000000000000000000000000000   # or real guardian; deploy-time only
export RECOVERY_ADDRESS=0x0000000000000000000000000000000000000000   # or cold treasury multisig
```

**PowerShell**

```powershell
$env:RPC = "https://atlantic.dplabs-internal.com"
$env:OWNER_PRIVATE_KEY = "0x..."
$env:OWNER = cast wallet address --private-key $env:OWNER_PRIVATE_KEY

$env:GUARDIAN_ADDRESS = "0x0000000000000000000000000000000000000000"
$env:RECOVERY_ADDRESS = "0x0000000000000000000000000000000000000000"
```

After deploy, save addresses for all later ops:

**Bash / Git Bash / WSL**

```bash
export USDC_ADDRESS=0x...   # MockUSDC from demo deploy
export GATE=0x...             # from console: ComplianceGate:
export MANDATE=0x...          # from console: AgentMandate:
```

**PowerShell**

```powershell
$env:USDC_ADDRESS = "0x..."
$env:GATE = "0x..."
$env:MANDATE = "0x..."
```

---

## Deploy demo stack (recommended — MockUSDC + mandate)

**Hackathon demo:** deploys owner-minted **Demo USDC** (`MockUSDC`), mints 100 USDC to deployer, then `ComplianceGate` + `AgentMandate`. Not Circle/mainnet USDC — demonstration only.

### Command

```bash
forge script script/DeployDemoAtlantic.s.sol:DeployDemoAtlantic \
  --rpc-url $RPC \
  --private-key $OWNER_PRIVATE_KEY \
  --broadcast
```

### Output parsing

```
=== Atlantic Demo Deploy ===
MockUSDC (demo token): 0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb
ComplianceGate: 0x4641Db9B566E8424A4D47553De9DbC3795abA5eb
AgentMandate: 0x8E5F17Ff345921A751774EeF393452A13699f2fc
Owner: 0x...
Minted to owner (raw): 100000000
```

| Console line | Save as | Use for |
|--------------|---------|---------|
| `MockUSDC` | `$USDC_ADDRESS` | approve / deposit |
| `ComplianceGate:` | `$GATE` | KYC allowlist (`setAllowed`) |
| `AgentMandate:` | `$MANDATE` | All mandate ops |

Then run setup: `forge script script/RunDemoAtlantic.s.sol:RunDemoAtlantic --broadcast` or follow `references/set-mandate.md`.

Live demo txs: `examples/DEMO_RESULTS.md`

### Verify MockUSDC

```bash
sleep 10
forge verify-contract $USDC_ADDRESS src/MockUSDC.sol:MockUSDC \
  --rpc-url $RPC \
  --verifier-url https://api.socialscan.io/pharos-atlantic-testnet/v1/explorer/command_api/contract \
  --verifier blockscout
```

---

## Deploy ComplianceGate and AgentMandate (existing USDC)

Use this path when you already have USDC on Atlantic (e.g. x402 test token). For hackathon judges, prefer **Deploy demo stack** above.

### Environment (existing USDC)

**Bash / Git Bash / WSL**

```bash
export RPC=https://atlantic.dplabs-internal.com
export OWNER_PRIVATE_KEY=0x...
export OWNER=$(cast wallet address --private-key $OWNER_PRIVATE_KEY)

export USDC_ADDRESS=0xE0BE08c77f415F577A1B3A9aD7a1Df1479564ec8   # Atlantic x402 test USDC
export GUARDIAN_ADDRESS=0x0000000000000000000000000000000000000000
export RECOVERY_ADDRESS=0x0000000000000000000000000000000000000000
```

**Guardian** is immutable after deploy (constructor only). **Recovery** can also be set later via `setRecovery(address)`.

### Overview

Deploys `ComplianceGate` (KYC allowlist) and `AgentMandate` (policy smart account) on Pharos Atlantic. The deployer becomes `owner`. Set `GUARDIAN_ADDRESS` and `RECOVERY_ADDRESS` before deploy — use `0x0000000000000000000000000000000000000000` to disable (not Solidity `address(0)` syntax in shell).

### Step 1: Dependencies and sources

```bash
forge install   # required if imports fail — OpenZeppelin + forge-std
```

If bootstrapping outside this repo, copy `assets/mandate/ComplianceGate.sol` and `assets/mandate/AgentMandate.sol` into the user's project at `src/`.

### Step 2: Deploy script

Use `script/DeployAgentMandate.s.sol` (or copy from `assets/mandate/DeployAgentMandate.s.sol`).

### Pre-deploy checks

```bash
# Confirm sufficient PHRS for gas (adjust MIN_PHRS as needed)
export MIN_PHRS=0.01
export GAS_BALANCE=$(cast balance $OWNER --rpc-url $RPC --ether)
node -e "if (parseFloat(process.env.GAS_BALANCE||'0') < parseFloat(process.env.MIN_PHRS||'0.01')) { console.error('ERROR: insufficient PHRS for deploy'); process.exit(1); } console.log('OK gas balance', process.env.GAS_BALANCE)"

# Confirm Atlantic chain
export CHAIN_ID=$(cast chain-id --rpc-url $RPC)
node -e "if (process.env.CHAIN_ID !== '688689') { console.error('ERROR: wrong chain — expected 688689 (Atlantic)'); process.exit(1); } console.log('OK chain', process.env.CHAIN_ID)"
```

### Command

```bash
forge script script/DeployAgentMandate.s.sol:DeployAgentMandate \
  --rpc-url $RPC \
  --private-key $OWNER_PRIVATE_KEY \
  --broadcast
```

### Parameters

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `USDC_ADDRESS` | address | Yes | USDC from `assets/tokens.json` (Atlantic) |
| `GUARDIAN_ADDRESS` | address | No | `0x000…000` to disable; can `freeze()` + post-expiry `finalizeExpiredMandate()` |
| `RECOVERY_ADDRESS` | address | No | Treasury for post-expiry sweep; `0x000…000` if unused at deploy |
| `--rpc-url` | string | Yes | Must be Atlantic RPC (`chainId 688689`) |
| `--private-key` | string | Yes | Owner/deployer via `$OWNER_PRIVATE_KEY` |

### Output parsing

Addresses appear in **forge script stdout** — lines emitted by `console.log` in the deploy script (not in broadcast JSON unless you read artifacts separately):

```
=== Deploy Result ===
ComplianceGate: 0x...
AgentMandate: 0x...
Owner: 0x...
Token (USDC): 0xE0BE08c77f415F577A1B3A9aD7a1Df1479564ec8
Guardian: 0x...
Recovery: 0x...
```

| Console line | Save as | Use for |
|--------------|---------|---------|
| `ComplianceGate:` | `$GATE` | KYC allowlist (`setAllowed`) |
| `AgentMandate:` | `$MANDATE` | All mandate ops |
| `Owner:` | should match `$OWNER` | Full control |
| `Guardian:` / `Recovery:` | verify deploy env | Role checks |

### Post-deploy sanity check

Before handoff to set-mandate / deposit:

```bash
export GATE=0x...      # paste from console
export MANDATE=0x...   # paste from console

export MANDATE_OWNER=$(cast call $MANDATE "owner()(address)" --rpc-url $RPC)
export GATE_OWNER=$(cast call $GATE "owner()(address)" --rpc-url $RPC)
node -e "const o=process.env.OWNER?.toLowerCase(); const mo=process.env.MANDATE_OWNER?.toLowerCase(); const go=process.env.GATE_OWNER?.toLowerCase(); if(!o||mo!==o||go!==o){console.error('ERROR: owner() mismatch on MANDATE or GATE');process.exit(1)} console.log('OK owner verified')"

cast call $MANDATE "guardian()(address)" --rpc-url $RPC
cast call $MANDATE "recovery()(address)" --rpc-url $RPC
```

Explorer: `https://atlantic.pharosscan.xyz/address/<CONTRACT_ADDRESS>`

### Error handling

| Error | Cause | Fix |
|-------|-------|-----|
| `insufficient funds` | Not enough PHRS for gas | `cast balance $OWNER --rpc-url $RPC --ether` |
| `connection refused` | Missing `--rpc-url` | `export RPC=https://atlantic.dplabs-internal.com` |
| `USDC_ADDRESS not found` | Env var missing | `export USDC_ADDRESS=0xE0BE...` |
| `import not found` / `File not found` | Dependencies missing | Run `forge install` after copying sources |
| `forge build` fails | Submodules not installed | `forge install` in project root |

> **Agent guidelines**
> 1. Complete Write Operation Pre-checks (see SKILL.md)
> 2. Recommend `RECOVERY_ADDRESS` = cold treasury (or `setRecovery` after deploy)
> 3. Run deploy with `--broadcast`; copy `$GATE` and `$MANDATE` from **console output**
> 4. Run post-deploy sanity reads; show explorer links for both contracts
> 5. If user wants verification: run verify commands below — **keep `sleep 10`** (indexer lag; see error table). Do not remove it thinking it's redundant.

---

## Verify ComplianceGate

```bash
sleep 10   # indexer lag — required before first verify attempt
forge verify-contract $GATE src/ComplianceGate.sol:ComplianceGate \
  --rpc-url $RPC \
  --verifier-url https://api.socialscan.io/pharos-atlantic-testnet/v1/explorer/command_api/contract \
  --verifier blockscout
```

**Chain ID:** `--rpc-url` must point at Atlantic (`688689`). If you use Pacific RPC by mistake, verification fails — always confirm `cast chain-id --rpc-url $RPC` returns `688689` before verifying.

On success, show: `https://atlantic.pharosscan.xyz/address/$GATE`

| Error | Cause | Fix |
|-------|-------|-----|
| `contract not found` | Indexer lag | Wait 10–15s (`sleep 10`) and retry — same as guideline above |

---

## Verify AgentMandate

```bash
sleep 10
forge verify-contract $MANDATE src/AgentMandate.sol:AgentMandate \
  --rpc-url $RPC \
  --verifier-url https://api.socialscan.io/pharos-atlantic-testnet/v1/explorer/command_api/contract \
  --verifier blockscout \
  --constructor-args $(cast abi-encode "constructor(address,address,address,address)" \
    $USDC_ADDRESS $GATE $GUARDIAN_ADDRESS $RECOVERY_ADDRESS)
```

Constructor args must match deploy **exactly** (`$GUARDIAN_ADDRESS`, `$RECOVERY_ADDRESS` as exported at deploy time).

On success, show: `https://atlantic.pharosscan.xyz/address/$MANDATE`

| Error | Cause | Fix |
|-------|-------|-----|
| `constructor arguments mismatch` | Wrong guardian/recovery in args | Match exact deploy env values |
| `contract not found` | Indexer lag | `sleep 10` and retry |
