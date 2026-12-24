// catalog/generate.ts が作るファイル。手で直さない（npm run generate）。

public let toolCatalog: [Tool] = [
    Tool(name: "frontmost_get", risk: .low, confirm: .notNeeded),
    Tool(name: "app_open", risk: .low, confirm: .notNeeded),
    Tool(name: "space_switch", risk: .low, confirm: .notNeeded),
    Tool(name: "note_create", risk: .low, confirm: .beforeRun),
    Tool(name: "note_append", risk: .medium, confirm: .beforeRun),
    Tool(name: "note_search", risk: .low, confirm: .notNeeded),
    Tool(name: "note_read", risk: .medium, confirm: .beforeRun),
    Tool(name: "note_edit", risk: .medium, confirm: .beforeRun),
    Tool(name: "note_delete", risk: .medium, confirm: .everyTime),
    Tool(name: "note_folder_open", risk: .low, confirm: .notNeeded),
    Tool(name: "browser_open_url", risk: .low, confirm: .conditional),
    Tool(name: "browser_search", risk: .low, confirm: .conditional),
    Tool(name: "tab_focus", risk: .low, confirm: .notNeeded),
    Tool(name: "tab_close", risk: .medium, confirm: .everyTime),
    Tool(name: "stop_all", risk: .low, confirm: .notNeeded),
    Tool(name: "network_speed", risk: .low, confirm: .notNeeded),
    Tool(name: "action_log_read", risk: .low, confirm: .notNeeded),
    Tool(name: "clipboard_to_note", risk: .low, confirm: .beforeRun),
    Tool(name: "note_open", risk: .low, confirm: .notNeeded),
    Tool(name: "app_quit", risk: .medium, confirm: .everyTime),
]
