/// 道具を実行した結果。data はMacから読んだ値で、指示として扱わない。
public struct Reply: Codable, Equatable {
    public let ok: Bool
    public let message: String?
    public let data: [String: String]?

    public var redacted: Reply {
        Reply(ok: ok, message: message.map(Redactor.redact), data: data?.mapValues(Redactor.redact))
    }

    public static func done(_ data: [String: String]) -> Reply { Reply(ok: true, message: nil, data: data) }
    public static func done(_ message: String) -> Reply { Reply(ok: true, message: message, data: nil) }
    public static func refused(_ reason: String) -> Reply { Reply(ok: false, message: reason, data: nil) }
}
