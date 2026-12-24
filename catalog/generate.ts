// カタログから、ヘルパー（Swift）用の一覧を作る。危険度と確認の書き写し間違いを防ぐため。
import { writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { implemented } from "./load.ts";

export const target = new URL("../helper/Sources/Domain/ToolCatalog.generated.swift", import.meta.url);

const confirm = {
  none: "notNeeded",
  conditional: "conditional",
  before_run: "beforeRun",
  every_time: "everyTime",
  approved_by_user: "approvedByUser",
  run_by_user: "runByUser",
} as const;

export const swift = `// catalog/generate.ts が作るファイル。手で直さない（npm run generate）。

public let toolCatalog: [Tool] = [
${implemented.map((t) => `    Tool(name: "${t.name}", risk: .${t.risk}, confirm: .${confirm[t.confirm]}),`).join("\n")}
]
`;

if (process.argv[1] === fileURLToPath(import.meta.url)) writeFileSync(target, swift);
