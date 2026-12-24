import Domain
import Ports

public struct FrontmostGet: ToolOperation {
    public let toolName = "frontmost_get"
    private let frontmost: FrontmostApp
    private let denylist: ReadDenylist

    public init(frontmost: FrontmostApp, denylist: ReadDenylist) {
        self.frontmost = frontmost
        self.denylist = denylist
    }

    public func target(_ args: [String: String]) -> String? { nil }

    public func prepare(_ args: [String: String]) -> Prepared { .ready(nil, run) }

    private func run() -> Reply {
        guard let app = frontmost.current() else { return .refused("いちばん前のアプリが分かりませんでした。") }
        if denylist.contains(app) { return .refused("読み取り禁止のアプリが前にあるので、名前は返しません。") }
        return .done(["app": app.name])
    }
}
