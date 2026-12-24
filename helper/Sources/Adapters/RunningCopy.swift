import AppKit

/// 同じアプリが2つ動かないように、後から開いた方を見分ける
public enum RunningCopy {
    public struct Copy {
        public let pid: pid_t
        public let launchedAt: Date?

        public init(pid: pid_t, launchedAt: Date?) {
            self.pid = pid
            self.launchedAt = launchedAt
        }
    }

    /// 識別名が同じで、先に動いているものがあれば true
    public static func isLater() -> Bool {
        guard let id = Bundle.main.bundleIdentifier else { return false }
        let mine = NSRunningApplication.current
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: id)
            .filter { $0.processIdentifier != mine.processIdentifier && !$0.isTerminated }
            .map { Copy(pid: $0.processIdentifier, launchedAt: $0.launchDate) }
        return isLater(Copy(pid: mine.processIdentifier, launchedAt: mine.launchDate), than: others)
    }

    /// 同時に開いた時に両方が終わらないよう、必ずどちらか1つを先とみなす。時刻が分からなければ番号で決める
    public static func isLater(_ mine: Copy, than others: [Copy]) -> Bool {
        others.contains { other in
            if let a = other.launchedAt, let b = mine.launchedAt, a != b { return a < b }
            return other.pid < mine.pid
        }
    }
}
