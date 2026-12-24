import Foundation

/// 本人がコピーしたもの。中身は持たない。
public struct Copy: Equatable {
    /// コピーのたびに変わる番号
    public let id: Int
    /// コピー元かもしれないアプリの bundle ID。分からなければ空
    public let sources: Set<String>
    /// 「秘密」や「一時的」の印が付いているか
    public let isMarkedSecret: Bool

    public init(id: Int, sources: Set<String>, isMarkedSecret: Bool) {
        self.id = id
        self.sources = sources
        self.isMarkedSecret = isMarkedSecret
    }
}

/// パスワードを扱うアプリ。macOSの「パスワード」は秘匿の印を付けないので、アプリで見分ける。
public enum SecretApps {
    private static let bundleIDs: Set<String> = [
        "com.apple.passwords", "com.apple.keychainaccess", "com.1password.1password", "com.agilebits.onepassword7",
        "com.bitwarden.desktop", "org.keepassxc.keepassxc", "com.lastpass.lastpass", "com.dashlane.dashlanephonefinal",
    ]

    public static func contains(_ bundleID: String) -> Bool {
        // 「パスワード」のメニューバー版など、同じ名前で始まるものも含める
        bundleIDs.contains { bundleID.lowercased() == $0 || bundleID.lowercased().hasPrefix($0 + ".") }
    }
}

/// コピーの番号と前面のアプリを見続け、どのアプリでコピーされたかを絞る。
/// 前に見てから今までの間に前面だったアプリは、どちらもコピー元の候補にする。
public struct CopyTracker {
    public private(set) var sources: Set<String> = []
    private var id: Int
    private var front: String?
    private var seenAt: TimeInterval
    /// これより長く見ていなければ、間に何があったか分からない
    private let longestGap: TimeInterval = 2

    public init(id: Int, front: String?, at time: TimeInterval) {
        self.id = id
        self.front = front
        self.seenAt = time
    }

    public mutating func observe(id: Int, front: String?, at time: TimeInterval) {
        if id != self.id {
            if let before = self.front, let front, time - seenAt <= longestGap {
                sources = [before, front]
            } else {
                sources = []
            }
        }
        self.id = id
        self.front = front
        seenAt = time
    }
}
