import Domain
import Ports

/// タブを扱う道具に共通の、選び方と答え方
enum TabRules {
    enum Choice { case one(Tab), several(Reply), refused(String) }

    private static let limit = 10

    static func find(_ word: String, _ args: [String: String], in tabs: Tabs) -> Choice {
        guard word.contains(where: { !$0.isWhitespace }) else { return .refused("探す言葉がありません。") }
        switch tabs.list(in: args["browser"]) {
        case .found(let all): return choose(all.filter { $0.matches(word) }, args["number"])
        case .notRunning: return .refused("ChromeかSafariが動いていません（ほかのブラウザのタブは、まだ扱えません）。")
        case .notAllowed: return .refused(permission)
        case .failed(let code): return .refused(unreadable(code))
        }
    }

    static func current(_ args: [String: String], in tabs: Tabs) -> Choice {
        switch tabs.current(in: args["browser"]) {
        case .found(let found): return found.first.map(Choice.one) ?? .refused("今のタブは扱えません（シークレットウィンドウや、空のページなど）。")
        case .notRunning: return .refused("ChromeかSafariが前にありません。ブラウザの名前か、タブの題名を言ってもらってください。")
        case .notAllowed: return .refused(permission)
        case .failed(let code): return .refused(unreadable(code))
        }
    }

    static func reply(_ result: TabResult, _ tab: Tab, done: String) -> Reply {
        switch result {
        case .done: return .done(["result": done, "tab": tab.title])
        case .changed: return .refused("その間にタブが動いたので、やめました。もう一度頼んでください。")
        case .stillOpen: return .refused("閉じるよう頼みましたが、まだ残っています。ページが確認を出しているかもしれません。")
        case .notAllowed: return .refused(permission)
        case .failed(let code): return .refused("タブを動かせませんでした（番号 \(code)）。")
        }
    }

    private static func choose(_ hits: [Tab], _ number: String?) -> Choice {
        if hits.isEmpty { return .refused("その言葉に合うタブは見つかりませんでした。") }
        if let number {
            guard let n = Int(number), (1...hits.count).contains(n) else { return .refused("その番号のタブはありません。") }
            return .one(hits[n - 1])
        }
        if hits.count == 1 { return .one(hits[0]) }

        let list = hits.prefix(limit).enumerated().map { "\($0 + 1). \($1.title)（\($1.host)、\($1.browser)）" }
        return .several(.done([
            "result": "2つ以上あるので、まだ何もしていません",
            "count": String(hits.count),
            "tabs": list.joined(separator: "\n"),
        ]))
    }

    private static func unreadable(_ code: Int) -> String { "タブを調べられませんでした（番号 \(code)）。" }

    private static let permission =
        "ブラウザを操作する許可がありません。本人に、システム設定の「オートメーション」で KurokoHelper のブラウザをオンにしてもらってください。"
}
