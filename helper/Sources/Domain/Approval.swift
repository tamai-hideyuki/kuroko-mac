/// 小窓に出す確認。Question に、その1回だけの番号を付けたもの
public struct Asked: Codable, Equatable {
    public let id: String
    public let title: String
    public let body: String
    public let note: String
    /// 出てから、答えを待つ秒数
    public let seconds: Double

    public init(id: String, title: String, body: String, note: String, seconds: Double) {
        self.id = id
        self.title = title
        self.body = body
        self.note = note
        self.seconds = seconds
    }

    private static let head = 24
    private static let tail = 34

    private var isLong: Bool { title.count > Self.head + Self.tail || title.contains(where: \.isNewline) }

    /// 小窓の見出し。何をするか（「消すね」など）は文の最後にあるので、長い時は途中を省く
    public var headline: String {
        let line = title.split(whereSeparator: \.isNewline).joined(separator: " ")
        return line.count > Self.head + Self.tail ? "\(line.prefix(Self.head))…\(line.suffix(Self.tail))" : line
    }

    /// 小窓の中身。見出しを省いた時は、省く前の文も見せる
    public var fullText: String { isLong ? "\(title)\n\n\(body)" : body }
}

/// ヘルパー → 小窓。ask が nil なら、出ている確認を閉じる
public struct ToWindow: Codable {
    public let ask: Asked?
    public init(ask: Asked?) { self.ask = ask }
}

/// 小窓 → ヘルパー
public struct Answer: Codable {
    public let id: String
    public let ok: Bool

    public init(id: String, ok: Bool) {
        self.id = id
        self.ok = ok
    }
}
