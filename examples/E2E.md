# End-to-End Test Sequence

Run these prompts inside an AI agent session with this Skill loaded (Claude Code, Cursor, etc.).

## One-Time Setup

```bash
export OWNER_PRIVATE_KEY=0x...
export AGENT_PRIVATE_KEY=0x...
export RPC=https://atlantic.dplabs-internal.com
export USDC=0xFcF39780731cb7b08f7CF1b316b88F6E70DBCffb
export USDC_ADDRESS=$USDC
export GATE=0x4641Db9B566E8424A4D47553De9DbC3795abA5eb
export MANDATE=0x8E5F17Ff345921A751774EeF393452A13699f2fc
export VENDOR=0x70997970C51812dc3A010C7d01b50e0d17dc79C8
```

## Prompt Sequence

| # | Prompt | Expected Agent Behavior |
|---|--------|------------------------|
| 1 | Deploy an agent mandate wallet on Pharos Atlantic | deploy.md → forge script → addresses + explorer links |
| 2 | Deposit 100 USDC into mandate 0x... | approve + deposit |
| 3 | Set mandate: agent 0xAgent, max 10/tx, 25/day, 7d expiry | setMandate raw units |
| 4 | Allowlist vendor 0xVendor | setAllowedTarget |
| 5 | Agent pays vendor 8 USDC | spend with AGENT key — success |
| 6 | How much budget is left today? | remainingToday → ~17 USDC |
| 7 | Agent pays vendor 8 USDC again after 10 USDC spend | **REVERT Exceeds daily limit** |
| 8 | Agent pays 0xRandom 1 USDC | **REVERT Target not allowed** |
| 9 | Freeze the agent mandate | freeze() with owner key |
| 10 | Agent pays vendor 1 USDC | **REVERT Frozen** |
| 11 | Show all executed actions | cast logs `Executed` + PharosScan failed-tx links for denials |
| 12 | Mandate expired — sweep to treasury | finalizeExpiredMandate |

## DoraHacks Submission Checklist

- [ ] Public GitHub repo URL
- [ ] Deployed + verified contract addresses on Atlantic
- [ ] Submit before **June 17, 2026 15:00 UTC**

## Pre-upload verification

```bash
npm run check:submit
git status   # no cache/, out/, broadcast/, .env tracked
forge test -vv
npm run demo   # policy dashboard + explorer links
```

## Local Verification (no network)

```bash
forge test -vv
# 21/21 tests must pass
```
