import Domain
import Ports

/// 入っているアプリを名前で開く。起動中なら前に出る。
public struct AppOpen: ToolOperation {
    public let toolName = "app_open"
    private let installed: InstalledApps
    private let opener: AppOpener

    public init(installed: InstalledApps, opener: AppOpener) {
        self.installed = installed
        self.opener = opener
    }

    public func target(_ args: [String: String]) -> String? { args["app"] }

    public func prepare(_ args: [String: String]) -> Prepared {
        guard let wanted = args["app"]?.lowercased(), !wanted.isEmpty else { return .refused("アプリの名前がありません。") }
        guard let app = installed.all().first(where: { $0.names.contains { $0.lowercased() == wanted } })
        else { return .refused("その名前のアプリは見つかりませんでした。") }
        return .ready(nil) {
            opener.open(app) ? .done("アプリを開くよう頼みました。前に出たかは確かめていません。") : .refused("アプリを開けませんでした。")
        }
    }
}
