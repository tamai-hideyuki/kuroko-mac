import Domain
import Ports

public struct ActionLogRead: ToolOperation {
    public let toolName = "action_log_read"
    private let reader: ActionLogReader
    private let usual = 5
    private let most = 20

    public init(reader: ActionLogReader) { self.reader = reader }

    public func target(_ args: [String: String]) -> String? { args["tool"] }

    public func prepare(_ args: [String: String]) -> Prepared {
        let count = args["count"].map { Int($0) ?? 0 } ?? usual
        guard (1...most).contains(count) else { return .refused("件数は、1から\(most)までの数で指定してください。") }
        return .ready(nil) {
            guard let entries = reader.entries() else { return .refused("記録を読めませんでした。") }
            // 読み返したこと自体は並べない
            let wanted = entries.filter { $0.tool != toolName && (args["tool"] == nil || $0.tool == args["tool"]) }
            let actions = Self.actions(wanted).suffix(count).reversed()
            if actions.isEmpty { return .done("当てはまる記録はありません。") }
            return .done(["count": String(actions.count), "actions": actions.joined(separator: "\n")])
        }
    }

    /// 「始めた」と「終わった」の2行を、1件にまとめる
    private static func actions(_ entries: [LogEntry]) -> [String] {
        var actions: [(entry: LogEntry, result: String?)] = []
        for entry in entries {
            switch entry.event {
            case "start":
                actions.append((entry, nil))
            case "done", "failed":
                let result = entry.event == "done" ? "終わった" : "うまくいかなかった"
                if let begun = actions.lastIndex(where: { $0.entry.tool == entry.tool && $0.result == nil }) {
                    actions[begun].result = result
                } else {
                    actions.append((entry, result))
                }
            default:
                actions.append((entry, words[entry.event] ?? entry.event))
            }
        }
        return actions.map { action in
            let target = action.entry.target.map { "（\($0)）" } ?? ""
            return "\(action.entry.time) \(action.entry.tool)\(target)：\(action.result ?? "始めたが、終わった記録がない")"
        }
    }

    private static let words = [
        "refused": "断った", "answered": "候補の一覧を返した", "stopped": "全部止めた", "released": "停止を解除した",
        "accepted": "変わった部品を本人が確かめた",
    ]
}
