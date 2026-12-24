import Foundation

/// 開いてよい形のURL。http と https だけで、名前やパスワードを埋め込んだものは作れない。
public struct WebAddress: Equatable {
    public let text: String
    public let host: String
    /// 情報を忍ばせる余地が小さい形か。「?」「#」がなく、短い。
    public let isSimple: Bool

    public init?(_ raw: String) {
        guard raw.count <= 2000, !raw.contains(where: { $0.isWhitespace || $0.isNewline }),
              let parts = URLComponents(string: raw),
              let scheme = parts.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = parts.host?.lowercased(), !host.isEmpty,
              parts.user == nil, parts.password == nil,
              let url = parts.url
        else { return nil }
        self.text = url.absoluteString
        self.host = host
        self.isSimple = parts.query == nil && parts.fragment == nil && url.absoluteString.count <= 200
    }

    public static func search(_ words: String) -> WebAddress? {
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = "www.google.com"
        parts.path = "/search"
        parts.queryItems = [URLQueryItem(name: "q", value: words)]
        // URLComponents は「+」をそのまま残し、検索側で空白に読まれる
        parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return parts.url.flatMap { WebAddress($0.absoluteString) }
    }
}
