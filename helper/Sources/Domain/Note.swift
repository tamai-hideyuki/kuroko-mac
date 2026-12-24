/// ヘルパーの中だけで使う。
public struct FoundNote: Equatable {
    public let id: String
    public let folder: String
    public let html: String
    public let text: String
    public let isLocked: Bool

    public init(id: String, folder: String, html: String, text: String, isLocked: Bool) {
        self.id = id
        self.folder = folder
        self.html = html
        self.text = text
        self.isLocked = isLocked
    }

    /// 書き戻しても崩れない見込みの、文字だけのメモか。知らないタグがあれば false。
    public var isPlain: Bool {
        let safe: Set<String> = ["div", "br", "h1", "h2", "h3", "b", "i", "u", "span", "font", "tt"]
        return html.split(separator: "<", omittingEmptySubsequences: false).dropFirst().allSatisfy { part in
            let tag = part.drop { $0 == "/" }.prefix { $0.isLetter || $0.isNumber }
            return safe.contains(tag.lowercased())
        }
    }
}

public struct NoteName: Equatable {
    public let id: String
    public let title: String
    public let folder: String

    public init(id: String = "", title: String, folder: String) {
        self.id = id
        self.title = title
        self.folder = folder
    }
}

public enum NoteFolders {
    /// 最初からあるフォルダ。画面では「メモ」、AppleScriptでは「Notes」になる（実機で確認）。
    public static let standard = "メモ"
    private static let standardInScript = "Notes"

    /// 画面とAppleScriptで名前が違うフォルダの、AppleScriptでの名前（どちらも実機で確認）
    public static func nameInScript(_ name: String) -> String? {
        [standard: standardInScript, "最近削除した項目": "Recently Deleted"][name]
    }

    /// 本人に見せる時の名前
    public static func shown(_ name: String) -> String { name == standardInScript ? standard : name }

    /// 秘密を置くフォルダと、消したメモの置き場は扱わない。後者のメモを消すと、元に戻せなくなる。
    public static let blocked = ["パスワード", "最近削除した項目", "Recently Deleted"]

    public static func isBlocked(_ name: String) -> Bool { blocked.contains(name) }
}
