public struct App: Equatable {
    public let name: String
    public let bundleID: String

    public init(name: String, bundleID: String) {
        self.name = name
        self.bundleID = bundleID
    }
}

/// このMacに入っているアプリ。names は表示名とファイル名（「メモ」と「Notes」など）。
public struct InstalledApp: Equatable {
    public let names: [String]
    public let path: String

    public init(names: [String], path: String) {
        self.names = names
        self.path = path
    }
}

/// 今動いている、画面を持つアプリ
public struct RunningApp: Equatable {
    public let names: [String]
    public let bundleID: String
    public let pid: Int32

    public init(names: [String], bundleID: String, pid: Int32) {
        self.names = names
        self.bundleID = bundleID
        self.pid = pid
    }

    /// 終了すると、この会話や、止める手段そのものが切れるアプリ
    public var mustStay: Bool {
        let id = bundleID.lowercased()
        return id.hasPrefix("com.anthropic.") || ["local.kuroko.helper", "com.apple.finder"].contains(id)
    }
}

/// 名前も中身もAIに返さないアプリ
public struct ReadDenylist {
    private let bundleIDs: Set<String>

    public init(bundleIDs: Set<String>) { self.bundleIDs = bundleIDs }

    public func contains(_ app: App) -> Bool { bundleIDs.contains(app.bundleID) }
}
