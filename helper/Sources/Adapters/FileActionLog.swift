import Domain
import Foundation
import Ports

/// 1行に1件、JSONで追記する。
public struct FileActionLog: ActionLog, ActionLogReader {
    private let file: URL
    private let tailBytes: UInt64 = 256 * 1024

    public init(file: URL) { self.file = file }

    public func entries() -> [LogEntry]? {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return nil }
        defer { try? handle.close() }
        guard let end = try? handle.seekToEnd(),
              (try? handle.seek(toOffset: end > tailBytes ? end - tailBytes : 0)) != nil,
              let data = try? handle.readToEnd()
        else { return nil }

        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "MM/dd HH:mm"
        let parser = ISO8601DateFormatter()
        // 途中で切れた最初の行は、読めないので飛ぶ
        return data.split(separator: 0x0A).compactMap { line in
            guard let entry = try? JSONDecoder().decode([String: String].self, from: Data(line)),
                  let time = entry["time"].flatMap({ parser.date(from: $0) }), let tool = entry["tool"], let event = entry["event"]
            else { return nil }
            return LogEntry(time: format.string(from: time), tool: tool, target: entry["target"], event: event)
        }
    }

    public func write(tool: String, target: String?, event: String) throws {
        // 外から来た名前なので、長すぎるものは切る
        var entry = ["time": ISO8601DateFormatter().string(from: Date()), "tool": String(tool.prefix(100)), "event": event]
        if let target { entry["target"] = String(target.prefix(100)) }
        var line = try JSONSerialization.data(withJSONObject: entry, options: [.sortedKeys])
        line.append(0x0A)

        if !FileManager.default.fileExists(atPath: file.path) {
            guard FileManager.default.createFile(atPath: file.path, contents: nil, attributes: [.posixPermissions: 0o600])
            else { throw CocoaError(.fileWriteUnknown) }
        }
        let handle = try FileHandle(forWritingTo: file)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: line)
    }
}
