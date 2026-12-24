import AppKit
import Domain
import Ports

public struct WorkspaceFrontmostApp: FrontmostApp {
    public init() {}

    public func current() -> App? {
        guard let app = NSWorkspace.shared.frontmostApplication,
              let name = app.localizedName,
              let bundleID = app.bundleIdentifier
        else { return nil }
        return App(name: name, bundleID: bundleID)
    }
}

public struct SessionScreenLock: ScreenLock {
    public init() {}

    public func isLocked() -> Bool {
        // 状態を取れない時は、ロック中とみなす
        guard let session = CGSessionCopyCurrentDictionary() as? [String: Any] else { return true }
        return session["CGSSessionScreenIsLocked"] as? Bool ?? false
    }
}
