// Claudeデスクトップアプリに kuroko を登録する。アプリが動いていると上書きされうるので、終わるのを待つ。
import { execFileSync, spawnSync } from "node:child_process";
import { copyFileSync, readFileSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";
import { setTimeout as sleep } from "node:timers/promises";
import { fileURLToPath } from "node:url";

const path = join(homedir(), "Library/Application Support/Claude/claude_desktop_config.json");
const server = fileURLToPath(new URL("./server.ts", import.meta.url));
const running = () => spawnSync("pgrep", ["-x", "Claude"]).status === 0;

if (running()) console.log("Claudeアプリを command＋Q で終了してください（待っています）");
while (running()) await sleep(1000);

const config = JSON.parse(readFileSync(path, "utf8"));
copyFileSync(path, `${path}.bak-kuroko`);
config.mcpServers = { ...config.mcpServers, kuroko: { command: process.execPath, args: [server] } };
writeFileSync(path, JSON.stringify(config, null, 2));
console.log("登録しました:", Object.keys(config.mcpServers).join(", "));
execFileSync("open", ["-a", "Claude"]);
