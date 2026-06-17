import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { StdioServerTransport } from "@modelcontextprotocol/sdk/server/stdio.js";
import { z } from "zod";
import { execSync } from "node:child_process";
import { resolve, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import {
  createWalletClient,
  http,
  parseUnits,
  type Address,
  type Hex,
} from "viem";
import { privateKeyToAccount } from "viem/accounts";
import { mandateAbi, erc20Abi } from "../../lib/abis.js";
import {
  RPC,
  MANDATE,
  USDC,
  GATE,
  auditMandate,
  requireEnv,
  explorerAddress,
  explorerTx,
  ownerWallet,
  agentWallet,
  pharosAtlantic,
} from "../../lib/chain.js";
import { config as loadEnv } from "dotenv";

loadEnv();

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");

const server = new McpServer({
  name: "pharos-agent-mandate",
  version: "0.1.0",
});

function ownerWalletClient() {
  return ownerWallet();
}

function agentWalletClient() {
  return agentWallet();
}

server.tool(
  "deployMandate",
  "Deploy MockUSDC + ComplianceGate + AgentMandate on Atlantic (forge broadcast).",
  {},
  async () => {
    const pk = requireEnv("OWNER_PRIVATE_KEY");
    execSync(
      `forge script script/DeployDemoAtlantic.s.sol:DeployDemoAtlantic --rpc-url ${RPC} --broadcast --private-key ${pk}`,
      { cwd: root, stdio: "pipe", env: process.env }
    );
    const out = execSync(
      `forge script script/DeployDemoAtlantic.s.sol:DeployDemoAtlantic --rpc-url ${RPC}`,
      { cwd: root, encoding: "utf8" }
    );
    return {
      content: [
        {
          type: "text" as const,
          text: `Deploy broadcast complete. Update .env with addresses from script output or broadcast/.\n${out.slice(-800)}`,
        },
      ],
    };
  }
);

server.tool(
  "setMandate",
  "Owner: configure agent key, per-tx max, 24-hour spend window limit, expiry, KYC.",
  {
    agentKey: z.string().describe("Agent session key address"),
    perTxMaxUsdc: z.string().describe("Human USDC e.g. 10"),
    dailyCapUsdc: z.string().describe("Human USDC e.g. 25"),
    expiryUnix: z.number().describe("Unix timestamp"),
    requireKyc: z.boolean().default(false),
  },
  async ({ agentKey, perTxMaxUsdc, dailyCapUsdc, expiryUnix, requireKyc }) => {
    const mandate = requireEnv("MANDATE") as Address;
    const hash = await ownerWalletClient().writeContract({
      address: mandate,
      abi: mandateAbi,
      functionName: "setMandate",
      args: [
        agentKey as Address,
        parseUnits(perTxMaxUsdc, 6),
        parseUnits(dailyCapUsdc, 6),
        BigInt(expiryUnix),
        requireKyc,
      ],
    });
    return {
      content: [{ type: "text", text: `setMandate tx: ${hash}\n${explorerTx(hash)}` }],
    };
  }
);

server.tool(
  "deposit",
  "Owner: approve and deposit USDC into mandate.",
  { amountUsdc: z.string().describe("Human USDC amount") },
  async ({ amountUsdc }) => {
    const mandate = requireEnv("MANDATE") as Address;
    const usdc = requireEnv("USDC_ADDRESS") as Address;
    const amount = parseUnits(amountUsdc, 6);
    const owner = ownerWalletClient();
    const approveHash = await owner.writeContract({
      address: usdc,
      abi: erc20Abi,
      functionName: "approve",
      args: [mandate, amount],
    });
    const depositHash = await owner.writeContract({
      address: mandate,
      abi: mandateAbi,
      functionName: "deposit",
      args: [amount],
    });
    return {
      content: [
        {
          type: "text",
          text: `approve: ${explorerTx(approveHash)}\ndeposit: ${explorerTx(depositHash)}`,
        },
      ],
    };
  }
);

server.tool(
  "allowTarget",
  "Owner: allowlist a spend recipient (maps to setAllowedTarget).",
  { target: z.string().describe("Recipient address") },
  async ({ target }) => {
    const mandate = requireEnv("MANDATE") as Address;
    const hash = await ownerWalletClient().writeContract({
      address: mandate,
      abi: mandateAbi,
      functionName: "setAllowedTarget",
      args: [target as Address, true],
    });
    return {
      content: [{ type: "text", text: `allowTarget tx: ${explorerTx(hash)}` }],
    };
  }
);

server.tool(
  "spend",
  "Agent: spend USDC to allowlisted target within policy.",
  {
    target: z.string(),
    amountUsdc: z.string(),
  },
  async ({ target, amountUsdc }) => {
    const mandate = requireEnv("MANDATE") as Address;
    const hash = await agentWalletClient().writeContract({
      address: mandate,
      abi: mandateAbi,
      functionName: "spend",
      args: [target as Address, parseUnits(amountUsdc, 6)],
    });
    return {
      content: [{ type: "text", text: `spend tx: ${hash}\n${explorerTx(hash)}` }],
    };
  }
);

server.tool(
  "freeze",
  "Owner or guardian: kill-switch — block all spends.",
  {},
  async () => {
    const mandate = requireEnv("MANDATE") as Address;
    const guardianPk = process.env.GUARDIAN_PRIVATE_KEY;
    const wallet = guardianPk
      ? createWalletClient({
          account: privateKeyToAccount(guardianPk as Hex),
          chain: pharosAtlantic,
          transport: http(RPC),
        })
      : ownerWalletClient();
    const hash = await wallet.writeContract({
      address: mandate,
      abi: mandateAbi,
      functionName: "freeze",
    });
    return {
      content: [{ type: "text", text: `freeze tx: ${explorerTx(hash)}` }],
    };
  }
);

server.tool(
  "audit",
  "Read-only: policy state, remaining 24-hour budget, balances.",
  {
    mandate: z.string().optional().describe("Override MANDATE env"),
  },
  async ({ mandate: mandateOverride }) => {
    const addr = (mandateOverride ?? MANDATE ?? requireEnv("MANDATE")) as Address;
    const a = await auditMandate(addr);
    const text = JSON.stringify(
      {
        mandate: addr,
        explorer: explorerAddress(addr),
        gate: GATE,
        usdc: USDC,
        policy: {
          agentKey: a.agentKey,
          perTxMaxRaw: a.perTxMax.toString(),
          dailyCapRaw: a.dailyCap.toString(),
          expiry: a.expiry.toString(),
          requireKyc: a.requireKyc,
        },
        state: {
          mandateBalanceRaw: a.mandateBalance.toString(),
          windowSpentRaw: a.windowSpent.toString(),
          remainingTodayRaw: a.remainingToday.toString(),
          frozen: a.frozen,
          finalized: a.finalized,
        },
      },
      null,
      2
    );
    return { content: [{ type: "text", text }] };
  }
);

server.tool(
  "finalizeExpiredMandate",
  "Owner/guardian/recovery: sweep full balance after expiry.",
  { to: z.string().describe("Treasury recipient") },
  async ({ to }) => {
    const mandate = requireEnv("MANDATE") as Address;
    const hash = await ownerWalletClient().writeContract({
      address: mandate,
      abi: mandateAbi,
      functionName: "finalizeExpiredMandate",
      args: [to as Address],
    });
    return {
      content: [{ type: "text", text: `finalize tx: ${explorerTx(hash)}` }],
    };
  }
);

async function main() {
  const transport = new StdioServerTransport();
  await server.connect(transport);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
