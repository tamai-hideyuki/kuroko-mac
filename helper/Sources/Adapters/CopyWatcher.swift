import AppKit
import Domain
import Ports

/// コピーされた時に前面にあったアプリを覚える。見るのは番号とアプリだけで、中身は頼まれるまで読まない。
public final class CopyWatcher: Clipboard {
    private let board = NSPasteboard.general
    private var tracker: CopyTracker
    private var timer: Timer?
    private var activity: NSObjectProtocol?
    private var observer: NSObjectProtocol?

    public init() { tracker = CopyTracker(id: NSPasteboard.general.changeCount, front: Self.front, at: Self.now) }

    public func start() {
        // 裏で休まされると、コピーの瞬間を見逃す
        activity = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep, reason: "コピー元のアプリを見分けるため")
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in self?.look() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        // コピーしてすぐ別のアプリに移っても、移る前のアプリを逃さない
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: nil
        ) { [weak self] _ in self?.look() }
    }

    public func latest() -> Copy {
        let id = look()
        let types = Set((board.pasteboardItems ?? []).flatMap(\.types).map(\.rawValue))
        let secret: Set<String> = [
            "org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType", "com.agilebits.onepassword",
        ]
        // iPhoneなどでコピーされたものは、このMacのどのアプリでもない
        let isRemote = types.contains("com.apple.is-remote-clipboard")
        return Copy(
            id: id, sources: isRemote ? [] : tracker.sources, isMarkedSecret: !types.isDisjoint(with: secret))
    }

    public func text(of copy: Copy) -> String? {
        guard board.changeCount == copy.id else { return nil }
        let text = board.string(forType: .string)
        return board.changeCount == copy.id ? text : nil
    }

    @discardableResult
    private func look() -> Int {
        let id = board.changeCount
        tracker.observe(id: id, front: Self.front, at: Self.now)
        return id
    }

    private static var front: String? { NSWorkspace.shared.frontmostApplication?.bundleIdentifier }
    private static var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
}
