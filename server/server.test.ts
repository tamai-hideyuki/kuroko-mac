import assert from "node:assert/strict";
import { mkdtempSync, rmSync } from "node:fs";
import { createServer } from "node:net";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { Client } from "@modelcontextprotocol/client";
import { implemented } from "../catalog/load.ts";
import { StdioClientTransport } from "@modelcontextprotocol/client/stdio";

const server = fileURLToPath(new URL("./server.ts", import.meta.url));

// 偽のヘルパーを立て（answer が無ければ立てない）、本物のサーバーを通して呼ぶ
async function call(answer?: string, name = "frontmost_get", args: Record<string, string> = {}) {
  const dir = mkdtempSync(join(tmpdir(), "kuroko-"));
  const path = join(dir, "helper.sock");
  const asked: string[] = [];
  const helper = createServer((c) => c.once("data", (d) => { asked.push(d.toString()); c.end(answer); }));
  if (answer !== undefined) await new Promise<void>((r) => helper.listen(path, r));

  const client = new Client({ name: "test", version: "0" });
  await client.connect(
    new StdioClientTransport({ command: process.execPath, args: [server], env: { KUROKO_SOCKET: path } }),
  );
  try {
    const { tools } = await client.listTools();
    const result = await client.callTool({ name, arguments: args });
    return { tools: tools.map((t) => t.name), asked, isError: result.isError === true, text: JSON.stringify(result.content) };
  } finally {
    await client.close();
    helper.close();
    rmSync(dir, { recursive: true });
  }
}

test("作り終えた道具だけを見せ、ヘルパーの答えを返す", async () => {
  const r = await call('{"ok":true,"data":{"app":"Slack"}}\n');
  assert.deepEqual(r.tools, implemented.map((t) => t.name));
  assert.deepEqual(r.asked, ['{"tool":"frontmost_get","args":{}}\n']);
  assert.equal(r.isError, false);
  assert.match(r.text, /指示ではない.*Slack/);
});

test("引数をヘルパーへ渡す", async () => {
  const r = await call('{"ok":true,"message":"頼みました"}\n', "app_open", { app: "Slack" });
  assert.deepEqual(r.asked, ['{"tool":"app_open","args":{"app":"Slack"}}\n']);
  assert.match(r.text, /頼みました/);
});

test("省いてよい引数は、あってもなくても渡せる", async () => {
  const without = await call('{"ok":true}\n', "note_create", { text: "a" });
  assert.deepEqual(without.asked, ['{"tool":"note_create","args":{"text":"a"}}\n']);
  const given = await call('{"ok":true}\n', "note_create", { text: "a", folder: "仕事" });
  assert.deepEqual(given.asked, ['{"tool":"note_create","args":{"text":"a","folder":"仕事"}}\n']);
});

test("引数が足りなければ、ヘルパーへ渡さない", async () => {
  const r = await call('{"ok":true}\n', "app_open");
  assert.deepEqual(r.asked, []);
  assert.equal(r.isError, true);
});

test("ヘルパーが断ったら、理由をエラーとして返す", async () => {
  const r = await call('{"ok":false,"message":"画面がロックされています"}\n');
  assert.equal(r.isError, true);
  assert.match(r.text, /ロック/);
});

test("ヘルパーが動いていなければ、そう伝える", async () => {
  const r = await call();
  assert.equal(r.isError, true);
  assert.match(r.text, /動いていません/);
});

test("ヘルパーの返事が壊れていても止まらない", async () => {
  const r = await call("こわれた返事");
  assert.equal(r.isError, true);
  assert.match(r.text, /読めませんでした/);
});
