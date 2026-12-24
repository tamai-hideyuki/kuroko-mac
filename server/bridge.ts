// ヘルパーに1件頼み、1件の答えを受け取る。判断はしない。
import { connect } from "node:net";
import { homedir } from "node:os";
import { join } from "node:path";
import { z } from "zod";

const Reply = z.object({
  ok: z.boolean(),
  message: z.string().optional(),
  data: z.record(z.string(), z.string()).optional(),
});
export type Reply = z.infer<typeof Reply>;

const defaultPath = join(homedir(), "Library/Application Support/kuroko/helper.sock");
const MAX_BYTES = 64 * 1024;
// 本人が確認の画面に答えるまで待つので、ヘルパー側の締め切り（90秒）より長くする
const TIMEOUT_MS = 120_000;

export function askHelper(tool: string, args: Record<string, string>): Promise<Reply> {
  const path = process.env.KUROKO_SOCKET ?? defaultPath;
  return new Promise((resolve) => {
    let received = "";
    const socket = connect(path);
    const finish = (reply: Reply) => {
      socket.destroy();
      resolve(reply);
    };
    const fail = (message: string) => finish({ ok: false, message });

    socket.setEncoding("utf8");
    socket.setTimeout(TIMEOUT_MS, () => fail("ヘルパーから返事がありません。実行されたかどうかは分かりません。"));
    socket.on("connect", () => socket.write(`${JSON.stringify({ tool, args })}\n`));
    socket.on("data", (chunk: string) => {
      received += chunk;
      if (received.length > MAX_BYTES) fail("ヘルパーの返事が長すぎます。");
    });
    socket.on("end", () => {
      try {
        finish(Reply.parse(JSON.parse(received)));
      } catch {
        fail("ヘルパーの返事を読めませんでした。実行されたかどうかは分かりません。");
      }
    });
    socket.on("error", (e: NodeJS.ErrnoException) =>
      fail(
        e.code === "ENOENT" || e.code === "ECONNREFUSED"
          ? "kurokoヘルパーが動いていません。本人に KurokoHelper を開いてもらってください。"
          : `ヘルパーにつながりませんでした（${e.code}）。`,
      ),
    );
  });
}
