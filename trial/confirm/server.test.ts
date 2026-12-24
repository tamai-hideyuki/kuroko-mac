import assert from "node:assert/strict";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { Client } from "@modelcontextprotocol/client";
import { StdioClientTransport } from "@modelcontextprotocol/client/stdio";

const server = fileURLToPath(new URL("./server.ts", import.meta.url));

async function call(mode: "legacy" | "auto", name: string, action?: "accept" | "decline" | "cancel") {
  const asked: string[] = [];
  const client = new Client(
    { name: "test", version: "0" },
    { capabilities: action ? { elicitation: { form: {} } } : {}, versionNegotiation: { mode } },
  );
  if (action) {
    client.setRequestHandler("elicitation/create", async (req) => {
      asked.push(req.params.message);
      return action === "accept" ? { action, content: {} } : { action };
    });
  }
  await client.connect(new StdioClientTransport({ command: process.execPath, args: [server] }));
  try {
    const result = await client.callTool({ name, arguments: {} });
    return { text: JSON.stringify(result.content), asked, version: client.getNegotiatedProtocolVersion() };
  } finally {
    await client.close();
  }
}

for (const mode of ["legacy", "auto"] as const) {
  test(`${mode}: あいさつは確認なしで返る`, async () => {
    const r = await call(mode, "trial_hello", "accept");
    assert.match(r.text, /対応: はい/);
    assert.equal(r.asked.length, 0);
    assert.equal(r.version === "2026-07-28", mode === "auto");
  });
  for (const [action, label] of [["accept", "OKされた"], ["decline", "断られた"], ["cancel", "閉じられた"]] as const) {
    test(`${mode}: 確認を1回出し、答えが返る（${action}）`, async () => {
      const r = await call(mode, "trial_confirm", action);
      assert.ok(r.text.includes(label), r.text);
      assert.equal(r.asked.length, 1);
    });
  }
  test(`${mode}: 確認画面に対応しないアプリでは、その旨を返す`, async () => {
    assert.match((await call(mode, "trial_confirm")).text, /対応していません/);
  });
}
