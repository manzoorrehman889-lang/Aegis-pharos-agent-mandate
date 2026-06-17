# Grant Agent a Budget

End-to-end happy path: deploy, fund, configure policy, allowlist vendor.

## Prompts (in order)

1. **Deploy** — "Deploy an agent mandate wallet on Pharos Atlantic with recovery set to my treasury"
2. **Deposit** — "Deposit 100 USDC into mandate `<MANDATE_ADDRESS>`"
3. **Set policy** — "Set mandate: agent `<AGENT>`, max 10 USDC per tx, 25 per day, expires in 7 days, require KYC"
4. **Allowlist** — "Allowlist vendor `<VENDOR>` on mandate and compliance gate"
5. **Spend** — "Agent pay vendor 8 USDC from mandate"

## Expected Results

- `MandateUpdated` event on pharosscan
- `Deposited` event with 100 USDC
- `Executed` event for 8 USDC spend
- `remainingToday()` returns ~17 USDC (17000000 raw)

## References

- `references/deploy.md`
- `references/set-mandate.md`
- `references/agent-spend.md`
