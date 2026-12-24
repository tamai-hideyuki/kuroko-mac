import Domain
import Ports

public struct FocusTab: ToolOperation {
    public let toolName = "tab_focus"
    private let tabs: Tabs

    public init(tabs: Tabs) { self.tabs = tabs }

    public func target(_ args: [String: String]) -> String? { args["word"] }

    public func prepare(_ args: [String: String]) -> Prepared {
        switch TabRules.find(args["word"] ?? "", args, in: tabs) {
        case .refused(let reason): return .refused(reason)
        case .several(let list): return .answer(list)
        case .one(let tab): return .ready(nil) { TabRules.reply(tabs.focus(tab), tab, done: "前に出しました") }
        }
    }
}
