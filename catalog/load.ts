import { readFileSync } from "node:fs";
import { parse } from "yaml";
import type { Tool } from "./rules.ts";

export const catalog: Tool[] = parse(readFileSync(new URL("./tools.yaml", import.meta.url), "utf8"));

// 作り終えた道具だけを並べる。ここにない道具は、サーバーにもヘルパーにも載らない。
const IMPLEMENTED = ["frontmost_get", "app_open", "space_switch", "note_create", "note_append", "note_search", "note_read", "note_edit", "note_delete", "note_folder_open", "browser_open_url", "browser_search", "tab_focus", "tab_close", "stop_all", "network_speed", "action_log_read", "clipboard_to_note", "note_open", "app_quit"];

export const implemented = IMPLEMENTED.map((name) => {
  const tool = catalog.find((t) => t.name === name);
  if (!tool) throw new Error(`カタログにない道具: ${name}`);
  return tool;
});
