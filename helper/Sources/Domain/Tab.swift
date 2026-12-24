public struct Tab: Equatable {
    public let browser: String
    public let window: String
    /// ウィンドウの中で左から何番目か（1から）
    public let index: Int
    public let title: String
    public let url: String

    public init(browser: String, window: String, index: Int, title: String, url: String) {
        self.browser = browser
        self.window = window
        self.index = index
        self.title = title
        self.url = url
    }

    /// 「?」以降には秘密が入りうるので、サイト名だけを使う
    public var host: String { WebAddress(url)?.host ?? "" }

    public func matches(_ word: String) -> Bool {
        title.lowercased().contains(word.lowercased()) || host.contains(word.lowercased())
    }
}
