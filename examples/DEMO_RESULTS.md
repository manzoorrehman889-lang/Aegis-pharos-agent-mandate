# Demo Results — Pharos Atlantic

**Demo USDC:** owner-minted test token (`MockUSDC`) — hackathon demonstration only, not mainnet or Circle USDC.

**Contract version:** hardened `AgentMandate` (input validation, `Denied_` revert reasons — no misleading `Denied` events).

## Judge walkthrough

| Step | What happened | Tx |
|------|---------------|-----|
| 1 | Owner funds mandate with **100 USDC** | [deposit](https://atlantic.pharosscan.xyz/tx/0x7ddc60aab6fad1735c1b4b98704bb1b9efa3e7cf8dc7cb6ca0521ca8985bcb6d) |
| 2 | Owner sets policy: **10 USDC/tx**, **25 USDC** per 24-hour spend window | [setMandate](https://atlantic.pharosscan.xyz/tx/0x6dadf5af10f3d81b3b6235adda4d8e623e7d3e93037ac5aae34083f1d4a603e9) |
| 3 | Agent spends **8 USDC** — **`Executed`** | [spend](https://atlantic.pharosscan.xyz/tx/0x5e81951f1fec0abf17b4787e080f29e2cc9214ac3f6af7e1a4ec26c7b4d61b8b) |
| 4 | Agent spends **10 USDC** — **`Executed`** (18 USDC in window) | [spend](https://atlantic.pharosscan.xyz/tx/0x563f889d20a2b04eabf9c27ba678c470c1a355019ec2ed38cfd0d5037f89c753) |
| 5 | Agent tries **8 USDC** — blocked (`Exceeds daily limit`, 26 > 25) | [revert](https://atlantic.pharosscan.xyz/tx/0x326d9c047b31c8767fabe16282abe7adfda2864792edcaccd5e7bdffcc884a1c) |
| 6 | Agent attempts **20 USDC** — blocked (`Exceeds per-tx limit`) | [revert](https://atlantic.pharosscan.xyz/tx/0x07e53c62f3b54349892e324cce09efd0d575313031fa2f5ffce2bd536cdd6174) |
| 7 | Owner **freezes** mandate | [freeze](https://atlantic.pharosscan.xyz/tx/0x95f434e55363092f6d031f527f1c9ff25ef205d593c75f77acc9a71b039c90d1) |
| 8 | Agent spend blocked — **`Frozen`** | [revert](https://atlantic.pharosscan.xyz/tx/0xb86b76fc985bd7fbb100d323c5a5c9df7bb90ae8b5abf25dc50d109d07f2fa56) |

**Happy-path proof:** open steps 3–4 on PharosScan — `Executed` events with `value` 8000000 and 10000000. Mandate balance after daily-window demo: **82 USDC** on-chain (100 − 8 − 10).

Failed spends show readable `Denied_(string)` revert reasons on PharosScan. Successful actions emit `Executed`.

---

**Owner:** `0x879Ec84477297D3bb91e069F7272dEB7d53f154a`  
**Agent session key:** `0x2f4fdf05c036e42eFd42385AA211ba1AFC5Fcc12`  
**Vendor (allowlisted):** `0x70997970C51812dc3A010C7d01b50e0d17dc79C8`

| Contract | Address | Explorer |
|----------|---------|----------|
| MockUSDC (demo token) | `0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb` | [view](https://atlantic.pharosscan.xyz/address/0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb) |
| ComplianceGate | `0x4641Db9B566E8424A4D47553De9DbC3795abA5eb` | [view](https://atlantic.pharosscan.xyz/address/0x4641Db9B566E8424A4D47553De9DbC3795abA5eb) |
| AgentMandate | `0x8E5F17Ff345921A751774EeF393452A13699f2fc` | [view](https://atlantic.pharosscan.xyz/address/0x8E5F17Ff345921A751774EeF393452A13699f2fc) |

Policy: **10 USDC/tx**, **25 USDC** per 24-hour spend window, 7-day expiry. **100 USDC** deposited. **18 USDC** spent in window demo (8 + 10).

**Status:** Full end-to-end demo complete — deposit, successful `Executed` spends, **24-hour window denial**, per-tx denial, freeze denial.

## Deploy transactions

| Step | Tx hash | Explorer |
|------|---------|----------|
| Deploy MockUSDC | `0x4634dc9c12fe65de0c21491a9c9b538cd0ec5e9f11ffd8c0ca7f9d32a6cc117d` | [link](https://atlantic.pharosscan.xyz/tx/0x4634dc9c12fe65de0c21491a9c9b538cd0ec5e9f11ffd8c0ca7f9d32a6cc117d) |
| Mint 100 USDC to owner | `0x7709c6ef90cfaad90f8853761ae289b094b0ff6db9a940c462737977c84d73be` | [link](https://atlantic.pharosscan.xyz/tx/0x7709c6ef90cfaad90f8853761ae289b094b0ff6db9a940c462737977c84d73be) |
| Deploy ComplianceGate | `0x554136fa2aee0b6d733ab3238b0966e8b9b984a65a837ef38957ca142779c0e0` | [link](https://atlantic.pharosscan.xyz/tx/0x554136fa2aee0b6d733ab3238b0966e8b9b984a65a837ef38957ca142779c0e0) |
| Deploy AgentMandate | `0x3fa04ea7409a08cb2fde175bac5ffdeaeb53d7d3c575ea37d143e14dc73ec752` | [link](https://atlantic.pharosscan.xyz/tx/0x3fa04ea7409a08cb2fde175bac5ffdeaeb53d7d3c575ea37d143e14dc73ec752) |

Deploy script: `forge script script/DeployDemoAtlantic.s.sol:DeployDemoAtlantic --broadcast`

## Setup and happy-path spend

| Step | Tx hash | Explorer |
|------|---------|----------|
| USDC `approve` mandate | `0x551762b6300f340b36dab55ef9367a9d054c7739deb98ad9860faa13c78b9d2a` | [link](https://atlantic.pharosscan.xyz/tx/0x551762b6300f340b36dab55ef9367a9d054c7739deb98ad9860faa13c78b9d2a) |
| `deposit(100 USDC)` | `0x7ddc60aab6fad1735c1b4b98704bb1b9efa3e7cf8dc7cb6ca0521ca8985bcb6d` | [link](https://atlantic.pharosscan.xyz/tx/0x7ddc60aab6fad1735c1b4b98704bb1b9efa3e7cf8dc7cb6ca0521ca8985bcb6d) |
| `setMandate` (10/tx, 25/window) | `0x6dadf5af10f3d81b3b6235adda4d8e623e7d3e93037ac5aae34083f1d4a603e9` | [link](https://atlantic.pharosscan.xyz/tx/0x6dadf5af10f3d81b3b6235adda4d8e623e7d3e93037ac5aae34083f1d4a603e9) |
| Allowlist vendor | `0x56d4562ce76d7a70b0dfc3cda789c529140ef9b71f1f607b630f54dc75000d40` | [link](https://atlantic.pharosscan.xyz/tx/0x56d4562ce76d7a70b0dfc3cda789c529140ef9b71f1f607b630f54dc75000d40) |
| Agent `spend(vendor, 8 USDC)` — **`Executed`** | `0x5e81951f1fec0abf17b4787e080f29e2cc9214ac3f6af7e1a4ec26c7b4d61b8b` | [link](https://atlantic.pharosscan.xyz/tx/0x5e81951f1fec0abf17b4787e080f29e2cc9214ac3f6af7e1a4ec26c7b4d61b8b) |
| Agent `spend(vendor, 10 USDC)` — **`Executed`** | `0x563f889d20a2b04eabf9c27ba678c470c1a355019ec2ed38cfd0d5037f89c753` | [link](https://atlantic.pharosscan.xyz/tx/0x563f889d20a2b04eabf9c27ba678c470c1a355019ec2ed38cfd0d5037f89c753) |

## Policy denial demos

### 24-hour spend window (hero denial)

Window limit is **25 USDC**. After 8 + 10 USDC spent, a third **8 USDC** spend would total **26 USDC** — blocked on-chain.

| Step | Amount | Result | Tx hash | Explorer |
|------|--------|--------|---------|----------|
| 1 | 8 USDC | **`Executed`** | `0x5e81951f1fec0abf17b4787e080f29e2cc9214ac3f6af7e1a4ec26c7b4d61b8b` | [link](https://atlantic.pharosscan.xyz/tx/0x5e81951f1fec0abf17b4787e080f29e2cc9214ac3f6af7e1a4ec26c7b4d61b8b) |
| 2 | 10 USDC | **`Executed`** | `0x563f889d20a2b04eabf9c27ba678c470c1a355019ec2ed38cfd0d5037f89c753` | [link](https://atlantic.pharosscan.xyz/tx/0x563f889d20a2b04eabf9c27ba678c470c1a355019ec2ed38cfd0d5037f89c753) |
| 3 | 8 USDC | **REVERT** `Exceeds daily limit` | `0x326d9c047b31c8767fabe16282abe7adfda2864792edcaccd5e7bdffcc884a1c` | [link](https://atlantic.pharosscan.xyz/tx/0x326d9c047b31c8767fabe16282abe7adfda2864792edcaccd5e7bdffcc884a1c) |

### Per-tx cap

| Denial | Amount | Tx hash | Explorer |
|--------|--------|---------|----------|
| **Exceeds per-tx limit** | 20 USDC → vendor | `0x07e53c62f3b54349892e324cce09efd0d575313031fa2f5ffce2bd536cdd6174` | [link](https://atlantic.pharosscan.xyz/tx/0x07e53c62f3b54349892e324cce09efd0d575313031fa2f5ffce2bd536cdd6174) |

## Freeze / unfreeze

| Step | Tx hash | Explorer |
|------|---------|----------|
| Owner `freeze()` | `0x95f434e55363092f6d031f527f1c9ff25ef205d593c75f77acc9a71b039c90d1` | [link](https://atlantic.pharosscan.xyz/tx/0x95f434e55363092f6d031f527f1c9ff25ef205d593c75f77acc9a71b039c90d1) |
| Agent spend → **Frozen** | `0xb86b76fc985bd7fbb100d323c5a5c9df7bb90ae8b5abf25dc50d109d07f2fa56` | [link](https://atlantic.pharosscan.xyz/tx/0xb86b76fc985bd7fbb100d323c5a5c9df7bb90ae8b5abf25dc50d109d07f2fa56) |
| Owner `unfreeze()` | `0x0a84ee7fcf519723092a6987469ce89e8c9dd150137f7ed877d2ce41135710d8` | [link](https://atlantic.pharosscan.xyz/tx/0x0a84ee7fcf519723092a6987469ce89e8c9dd150137f7ed877d2ce41135710d8) |

---

## Previous deployment (superseded)

Earlier Atlantic stack at `0x57c1...` / `0x4FBc...` / `0x4dC2...` — pre-hardening contract. Retained for historical judge links only.
