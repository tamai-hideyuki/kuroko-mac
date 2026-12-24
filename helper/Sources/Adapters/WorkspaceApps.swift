import AppKit
import Darwin
import Domain
import Ports

public struct WorkspaceApps: RunningApps {
    private let seconds: TimeInterval = 4

    public init() {}

    public func all() -> [RunningApp] {
        NSWorkspace.shared.runningApplications.compactMap { app in
            guard app.activationPolicy == .regular, let bundleID = app.bundleIdentifier else { return nil }
            let file = app.bundleURL?.deletingPathExtension().lastPathComponent
            return RunningApp(names: [app.localizedName, file].compactMap { $0 }, bundleID: bundleID, pid: app.processIdentifier)
        }
    }

    public func quit(_ app: RunningApp) -> QuitResult {
        // 確認の間に終わって、番号が別のアプリに使われていたら、触らない
        guard let target = NSRunningApplication(processIdentifier: app.pid), target.bundleIdentifier == app.bundleID
        else { return .failed }
        guard target.terminate() else { return .failed }

        let deadline = Date().addingTimeInterval(seconds)
        while Date() < deadline {
            // 0 は何も送らず、まだ動いているかだけを聞く
            if kill(app.pid, 0) != 0, errno == ESRCH { return .done }
            usleep(100_000)
        }
        return .stillRunning
    }
}
