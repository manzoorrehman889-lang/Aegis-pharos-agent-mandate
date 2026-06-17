import { createServer } from "node:http";
import type { IncomingMessage, ServerResponse } from "node:http";
import { config as loadEnv } from "dotenv";

loadEnv();

const PORT = Number(process.env.X402_DEMO_PORT ?? 3402);
const PAY_TO = process.env.DEMO_VENDOR ?? process.env.PAY_TO ?? "0x70997970C51812dc3A010C7d01b50e0d17dc79C8";
const AMOUNT = process.env.X402_DEMO_AMOUNT ?? "1.0";

const paid = new Set<string>();

createServer((req: IncomingMessage, res: ServerResponse) => {
  const proof = req.headers["x-payment-proof"] as string | undefined;
  const url = req.url ?? "/";

  if (proof && paid.has(proof)) {
    res.writeHead(200, { "Content-Type": "application/json" });
    res.end(JSON.stringify({ ok: true, resource: "premium-data", paymentProof: proof }));
    return;
  }

  if (proof) {
    paid.add(proof);
    res.writeHead(200, { "Content-Type": "application/json" });
    res.end(JSON.stringify({ ok: true, resource: "premium-data", paymentProof: proof }));
    return;
  }

  res.writeHead(402, { "Content-Type": "application/json" });
  res.end(
    JSON.stringify({
      status: 402,
      message: "Payment Required",
      invoice: {
        payTo: PAY_TO,
        amount: AMOUNT,
        asset: "USDC",
        network: "pharos-atlantic",
        resource: url,
      },
    })
  );
}).listen(PORT, () => {
  console.log(`x402 mock server http://127.0.0.1:${PORT}/paid-resource`);
  console.log(`Invoice: ${AMOUNT} USDC → ${PAY_TO}`);
});
