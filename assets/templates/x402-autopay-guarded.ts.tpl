// x402 guarded pay: route 402 payments through mandate.spend()

// Requires @x402/fetch — customize facilitator for Pharos Atlantic



import { createPublicClient, createWalletClient, http, parseUnits } from "viem";

import { privateKeyToAccount } from "viem/accounts";



const RPC = process.env.RPC!;

const MANDATE = process.env.MANDATE as `0x${string}`;

const agent = privateKeyToAccount(process.env.AGENT_PRIVATE_KEY as `0x${string}`);



const publicClient = createPublicClient({ transport: http(RPC) });

const client = createWalletClient({ account: agent, transport: http(RPC) });



const mandateAbi = [

  {

    name: "allowedTarget",

    type: "function",

    stateMutability: "view",

    inputs: [{ name: "", type: "address" }],

    outputs: [{ name: "", type: "bool" }],

  },

  {

    name: "finalized",

    type: "function",

    stateMutability: "view",

    inputs: [],

    outputs: [{ name: "", type: "bool" }],

  },

  {

    name: "spend",

    type: "function",

    inputs: [

      { name: "target", type: "address" },

      { name: "value", type: "uint256" },

    ],

  },

] as const;



export async function payViaMandate(payTo: `0x${string}`, amountUsdc: string) {

  const isFinalized = await publicClient.readContract({

    address: MANDATE,

    abi: mandateAbi,

    functionName: "finalized",

  });

  if (isFinalized) {

    throw new Error("Execution halted: mandate is finalized. No further spends allowed.");

  }



  const isAllowed = await publicClient.readContract({

    address: MANDATE,

    abi: mandateAbi,

    functionName: "allowedTarget",

    args: [payTo],

  });

  if (!isAllowed) {

    throw new Error(`Dynamic payee ${payTo} is not allowed on the mandate. Requesting owner intervention.`);

  }



  const amount = parseUnits(amountUsdc, 6);

  return client.writeContract({

    address: MANDATE,

    abi: mandateAbi,

    functionName: "spend",

    args: [payTo, amount],

  });

}



// Usage: on HTTP 402, parse payTo + amount from invoice, call payViaMandate, retry fetch

