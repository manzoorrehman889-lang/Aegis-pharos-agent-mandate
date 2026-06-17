# Aegis MCP Server

Typed MCP tools for `pharos-agent-mandate` on Pharos Atlantic.

## Tools

| Tool | Description |
|------|-------------|
| `deployMandate` | Deploy demo stack via Foundry |
| `setMandate` | Configure spending policy |
| `deposit` | Fund mandate with USDC |
| `allowTarget` | Allowlist spend recipient |
| `spend` | Agent spend within policy |
| `freeze` | Kill-switch |
| `audit` | Read policy + remaining budget |
| `finalizeExpiredMandate` | Post-expiry sweep |

## Setup

```bash
npm install
cp .env.example .env   # OWNER_PRIVATE_KEY, AGENT_PRIVATE_KEY, MANDATE, USDC_ADDRESS, RPC
```

## Run

```bash
npm run mcp
```

## Cursor MCP config

Add to `.cursor/mcp.json` (or Cursor Settings → MCP):

```json
{
  "mcpServers": {
    "pharos-agent-mandate": {
      "command": "npx",
      "args": ["tsx", "mcp/src/index.ts"],
      "cwd": "/path/to/pharos-agent-mandate",
      "env": {
        "RPC": "https://atlantic.dplabs-internal.com",
        "MANDATE": "0x...",
        "USDC_ADDRESS": "0x...",
        "OWNER_PRIVATE_KEY": "0x...",
        "AGENT_PRIVATE_KEY": "0x..."
      }
    }
  }
}
```

Prefer loading secrets from `.env` in the project root when using `cwd` above.
