// Claudeデスクトップアプリの設定に足す内容を、このMacの実際のパスで表示する。ファイルは書き換えない。
import { fileURLToPath } from "node:url";

const server = fileURLToPath(new URL("./server.ts", import.meta.url));
console.log(JSON.stringify({ mcpServers: { "kuroko-trial": { command: process.execPath, args: [server] } } }, null, 2));
