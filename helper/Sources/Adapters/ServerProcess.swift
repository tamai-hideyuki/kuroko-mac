import Darwin
import Foundation

/// Claudeアプリが直接起動した、kurokoのMCPサーバーを探す。見るだけで、何も頼まない。
/// 毎秒見ても重くならないよう、見つけたものを覚えておき、いなくなった時だけ探し直す。
public final class ServerProcess {
    private let claudeConfig: URL
    private let claudeFolder = "/Applications/Claude.app/"
    /// 見つからない間、全部のプログラムを調べる間隔
    private let searchEvery: TimeInterval = 5

    private var script: String?
    private var configDate: Date?
    private var found: pid_t?
    private var searchedAt = Date.distantPast

    public init(claudeConfig: URL) { self.claudeConfig = claudeConfig }

    public func isRunning() -> Bool {
        let written = claudeConfig.modified
        if script == nil || written != configDate {
            configDate = written
            script = registeredScript()
        }
        guard let script else { return false }

        // 番号は使い回されるので、覚えたものも中身を確かめる
        if let found {
            if isServer(found, script) { return true }
            self.found = nil
            searchedAt = .distantPast
        }
        guard Date().timeIntervalSince(searchedAt) >= searchEvery else { return false }
        searchedAt = Date()
        found = allPIDs().first { isServer($0, script) }
        return found != nil
    }

    private func isServer(_ pid: pid_t, _ script: String) -> Bool {
        guard let parent = parentPID(of: pid), executablePath(of: parent)?.hasPrefix(claudeFolder) == true
        else { return false }
        return arguments(of: pid).contains(script)
    }

    /// 登録にある server.ts の場所
    private func registeredScript() -> String? {
        guard let data = try? Data(contentsOf: claudeConfig),
              let config = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let servers = config["mcpServers"] as? [String: Any],
              let entry = servers["kuroko"] as? [String: Any]
        else { return nil }
        return (entry["args"] as? [String])?.first
    }

    private func allPIDs() -> [pid_t] {
        // 数えてから読むまでに増えることがあるので、多めに取る
        var pids = [pid_t](repeating: 0, count: Int(proc_listallpids(nil, 0)) + 64)
        let count = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        return pids.prefix(max(0, Int(count))).filter { $0 > 0 }
    }

    private func parentPID(of pid: pid_t) -> pid_t? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size, info.pbi_ppid > 1 else { return nil }
        return pid_t(info.pbi_ppid)
    }

    private func executablePath(of pid: pid_t) -> String? {
        var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { return nil }
        return String(cString: buffer)
    }

    private func arguments(of pid: pid_t) -> [String] {
        var name = [CTL_KERN, KERN_PROCARGS2, pid]
        var size = 0
        guard sysctl(&name, 3, nil, &size, nil, 0) == 0, size > 0 else { return [] }
        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctl(&name, 3, &buffer, &size, nil, 0) == 0 else { return [] }
        return Self.arguments(in: Array(buffer.prefix(size)))
    }

    /// 並びは、個数（4バイト）、本体の場所、0の詰め物、引数、環境変数。環境変数には秘密が入りうるので、引数までしか読まない
    public static func arguments(in bytes: [UInt8]) -> [String] {
        guard bytes.count > 4 else { return [] }
        let count = bytes[0..<4].enumerated().reduce(0) { $0 + Int($1.element) << (8 * $1.offset) }
        guard let pathEnd = bytes[4...].firstIndex(of: 0),
              let start = bytes[pathEnd...].firstIndex(where: { $0 != 0 })
        else { return [] }
        return bytes[start...].split(separator: 0, maxSplits: count, omittingEmptySubsequences: false)
            .prefix(count).map { String(decoding: $0, as: UTF8.self) }
    }
}
