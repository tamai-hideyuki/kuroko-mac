import AppKit
import Domain
import Foundation

/// 小窓のために、kurokoの様子を外から見る。読むだけで、ヘルパーには頼まない。
/// 1本の列（キュー）からだけ呼ぶこと。
public final class KurokoSight {
    private let stopped: URL
    private let baseline: URL
    private let logFile: URL
    private let log: FileActionLog
    private let watch: ConfigWatch
    private let server: ServerProcess
    private let helper = KnownApp(id: "local.kuroko.helper")
    private let claude = KnownApp(path: "/Applications/Claude.app")

    private var last: LogEntry?
    private var logDate: Date?
    private var changed = false
    private var baselineDate: Date?
    private var checkedAt = Date.distantPast
    /// 部品の指紋は全ファイルを読むので、たまにだけ取る。頼みのたびの確認は、ヘルパーがする
    private let checkEvery: TimeInterval = 600
    /// 変わっている間は、元に戻ったらすぐ分かるようにする
    private let checkEveryWhileChanged: TimeInterval = 30

    public init() {
        let support = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        let folder = support.appendingPathComponent("kuroko")
        let config = support.appendingPathComponent("Claude/claude_desktop_config.json")
        stopped = folder.appendingPathComponent("stopped")
        baseline = folder.appendingPathComponent("baseline.json")
        logFile = folder.appendingPathComponent("actions.jsonl")
        log = FileActionLog(file: logFile)
        watch = ConfigWatch(
            claudeConfig: config, knownHosts: folder.appendingPathComponent("known-hosts.txt"), baseline: baseline)
        server = ServerProcess(claudeConfig: config)
    }

    public func look() -> Sight {
        let helper = self.helper.running()
        let claude = self.claude.running() != nil

        let written = logFile.modified
        if written != logDate {
            logDate = written
            last = log.entries()?.last
            // 断ったのは、部品が変わったからかもしれない
            if last?.event == "refused" { checkedAt = .distantPast }
        }
        // 本人がOKした直後は、すぐ見直す
        let confirmed = baseline.modified
        if confirmed != baselineDate || Date().timeIntervalSince(checkedAt) > (changed ? checkEveryWhileChanged : checkEvery) {
            baselineDate = confirmed
            changed = !watch.changes().isEmpty
            checkedAt = Date()
        }

        let started = helper?.launchDate ?? .distantPast
        return Sight(
            claudeApp: claude, server: claude && server.isRunning(), helper: helper != nil,
            stopped: FileManager.default.fileExists(atPath: stopped.path), changed: changed,
            last: last, lastIsCurrent: (written ?? .distantPast) >= started,
            sinceLast: Date().timeIntervalSince(written ?? .distantPast))
    }
}

/// 1つのアプリが動いているかを見る。
/// 動いているアプリの一覧をmacOSに聞くのは重いので、見つけたら覚えておき、終わった時だけ聞き直す。
private final class KnownApp {
    private let path: String?
    private var id: String?
    private var found: NSRunningApplication?

    init(id: String) {
        self.id = id
        path = nil
    }

    /// 識別名は、アプリ本体から読む
    init(path: String) { self.path = path }

    func running() -> NSRunningApplication? {
        // 0 を送ると、何もせずに、いるかどうかだけが分かる
        if let found, found.processIdentifier > 0, kill(found.processIdentifier, 0) == 0 { return found }
        id = id ?? path.flatMap { Bundle(path: $0)?.bundleIdentifier }
        guard let id else { return nil }
        found = NSRunningApplication.runningApplications(withBundleIdentifier: id)
            .first { path == nil || $0.bundleURL?.path == path }
        return found
    }
}

extension URL {
    /// 最後に書かれた時刻。なければ nil
    var modified: Date? {
        (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date
    }
}
