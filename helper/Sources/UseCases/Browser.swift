import Domain
import Ports

private enum Choice { case browser(InstalledApp?), refused(String) }

/// 名前がぴったりのものを優先し、なければ一部だけ合うもの（「Chrome」で Google Chrome）を1つに決まる時だけ使う
private func choose(_ name: String?, from opener: WebOpener) -> Choice {
    guard let wanted = name?.lowercased() else { return .browser(nil) }
    let all = opener.browsers()
    if let exact = all.first(where: { $0.names.contains { $0.lowercased() == wanted } }) { return .browser(exact) }
    let partial = all.filter { !wanted.isEmpty && $0.names.contains { $0.lowercased().contains(wanted) } }
    return partial.count == 1
        ? .browser(partial[0]) : .refused("その名前のブラウザが見つからないか、1つに決まりませんでした。")
}

public struct BrowserOpenURL: ToolOperation {
    public let toolName = "browser_open_url"
    private let opener: WebOpener
    private let known: KnownHosts

    public init(opener: WebOpener, known: KnownHosts) {
        self.opener = opener
        self.known = known
    }

    /// 「?」以降に秘密が入りうるので、サイト名だけを記録する
    public func target(_ args: [String: String]) -> String? { args["url"].flatMap(WebAddress.init)?.host }

    public func prepare(_ args: [String: String]) -> Prepared {
        guard let address = args["url"].flatMap(WebAddress.init)
        else { return .refused("開けるのは、http か https の正しいURLだけです。") }

        let browser: InstalledApp?
        switch choose(args["browser"], from: opener) {
        case .refused(let reason): return .refused(reason)
        case .browser(let chosen): browser = chosen
        }

        let isNew = !known.contains(address.host)
        let note = isNew
            ? "\(address.host) は初めて開くサイトです。OKを押すと、次からこのサイトの短いURLは、聞かずに開きます。"
            : "長いか、「?」や「#」の後に情報が付いたURLなので、確認しています。"
        let question = isNew || !address.isSimple
            ? Question(title: "このページを\(browser.map { "「\($0.names[0])」で" } ?? "")開くね。合ってる？", body: address.text, note: note) : nil
        return .ready(question) {
            guard opener.open(address, with: browser) else { return .refused("ブラウザで開けませんでした。") }
            if isNew { known.add(address.host) }
            return .done("ブラウザで開くよう頼みました。")
        }
    }
}

public struct BrowserSearch: ToolOperation {
    public let toolName = "browser_search"
    private let opener: WebOpener

    public init(opener: WebOpener) { self.opener = opener }

    public func target(_ args: [String: String]) -> String? { "\(args["words"]?.count ?? 0)文字" }

    public func prepare(_ args: [String: String]) -> Prepared {
        guard let words = args["words"], words.contains(where: { !$0.isWhitespace }), words.count <= 500,
              let address = WebAddress.search(words)
        else { return .refused("検索する言葉が空か、長すぎます。") }

        let browser: InstalledApp?
        switch choose(args["browser"], from: opener) {
        case .refused(let reason): return .refused(reason)
        case .browser(let chosen): browser = chosen
        }

        let question = words.count > 100 || Self.looksLikeKey(words)
            ? Question(
                title: "この言葉を検索するね。合ってる？", body: words,
                note: "長いか、キーらしい文字があるので、確認しています。OKを押すと、Googleに送られます。")
            : nil
        return .ready(question) {
            opener.open(address, with: browser)
                ? .done("検索結果をブラウザで開くよう頼みました。") : .refused("ブラウザで開けませんでした。")
        }
    }

    /// 英数字と記号が20文字以上続くものは、キーやトークンかもしれない
    static func looksLikeKey(_ words: String) -> Bool {
        words.split(whereSeparator: \.isWhitespace).contains { word in
            word.split { !$0.isASCII }.contains { $0.count >= 20 }
        }
    }
}
