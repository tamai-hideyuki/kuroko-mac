// 第0段階の1「Claudeアプリで確認がどう出るか」を見るためだけのサーバー。
// Macには何もしない。確かめ終わったら trial/ ごと消す。
import { inputRequired, inputResponse, McpServer, type ServerContext } from "@modelcontextprotocol/server";
import { serveStdio } from "@modelcontextprotocol/server/stdio";
import { z } from "zod";

const text = (s: string) => ({ content: [{ type: "text" as const, text: s }] });

serveStdio(() => {
  const server = new McpServer({ name: "kuroko-trial", version: "0.0.0" });

  const canAsk = (ctx: ServerContext) => {
    const caps =
      ctx.mcpReq.envelope?.["io.modelcontextprotocol/clientCapabilities"] ?? server.server.getClientCapabilities();
    return caps?.elicitation !== undefined;
  };

  server.registerTool(
    "trial_hello",
    {
      title: "お試し：あいさつ",
      description: "kurokoのお試し用。確認なしで一言返すだけで、Macには何もしない。",
      annotations: { readOnlyHint: true, openWorldHint: false },
    },
    async (ctx) => text(`つながっています。アプリが確認画面に対応: ${canAsk(ctx) ? "はい" : "いいえ"}`),
  );

  server.registerTool(
    "trial_confirm",
    {
      title: "お試し：確認",
      description: "kurokoのお試し用。サーバーから本人に確認を出し、答えを返すだけで、Macには何もしない。",
      annotations: { readOnlyHint: true, openWorldHint: false },
    },
    async (ctx) => {
      if (!canAsk(ctx)) return text("このアプリは、サーバーからの確認画面に対応していません。");
      const answer = inputResponse(ctx.mcpReq.inputResponses, "ok");
      if (answer.kind !== "elicit") {
        return inputRequired({
          inputRequests: {
            ok: inputRequired.elicit({
              message: "【お試し】Zedを終了するね。これで合ってる？（実際には何もしません）",
              requestedSchema: z.object({}),
            }),
          },
        });
      }
      const label = { accept: "OKされた", decline: "断られた", cancel: "答えずに閉じられた" }[answer.action];
      return text(`確認の結果: ${label}（${answer.action}）`);
    },
  );

  return server;
});
