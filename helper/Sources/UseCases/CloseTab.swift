import Domain
import Ports

public struct CloseTab: ToolOperation {
    public let toolName = "tab_close"
    private let tabs: Tabs

    public init(tabs: Tabs) { self.tabs = tabs }

    public func target(_ args: [String: String]) -> String? { args["word"] ?? "今のタブ" }

    public func prepare(_ args: [String: String]) -> Prepared {
        let choice = args["word"].map { TabRules.find($0, args, in: tabs) } ?? TabRules.current(args, in: tabs)
        switch choice {
        case .refused(let reason): return .refused(reason)
        case .several(let list): return .answer(list)
        case .one(let tab):
            let question = Question(
                title: "このタブを閉じるね、合ってる？",
                body: "\(tab.title)\n\(tab.host)（\(tab.browser)）",
                note: "書きかけの入力は消えることがあります。ふだんは shift＋command＋T で開き直せます。")
            return .ready(question) { TabRules.reply(tabs.close(tab), tab, done: "閉じました") }
        }
    }
}
