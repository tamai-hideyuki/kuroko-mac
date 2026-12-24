import Domain
import Ports

public struct AppQuit: ToolOperation {
    public let toolName = "app_quit"
    private let running: RunningApps

    public init(running: RunningApps) { self.running = running }

    public func target(_ args: [String: String]) -> String? { args["app"] }

    public func prepare(_ args: [String: String]) -> Prepared {
        guard let wanted = args["app"]?.lowercased(), wanted.contains(where: { !$0.isWhitespace })
        else { return .refused("アプリの名前がありません。") }

        let all = running.all()
        let exact = all.filter { $0.names.contains { $0.lowercased() == wanted } }
        // 「Chrome」で「Google Chrome」を見つける
        let hits = exact.isEmpty ? all.filter { $0.names.contains { $0.lowercased().contains(wanted) } } : exact
        guard let app = hits.first else { return .refused("その名前のアプリは動いていません。") }
        guard hits.count == 1 else { return .refused("その名前のアプリが2つ以上動いているので、1つに決められません。") }
        if app.mustStay { return .refused("このアプリは終了しません。会話や、kurokoの操作が切れるためです。本人に閉じてもらってください。") }

        let name = app.names.first ?? wanted
        let question = Question(
            title: "「\(name)」を終了するね。合ってる？",
            body: name,
            note: "開いているウィンドウは全部閉じます。実行中の作業は止まることがあります。保存するか聞かれたら、そのアプリの画面で選んでください。")
        return .ready(question) {
            switch running.quit(app) {
            case .done: return .done("終了しました。")
            case .stillRunning: return .refused("終了を頼みましたが、まだ動いています。保存するかなどを、そのアプリが聞いているかもしれません。")
            case .failed: return .refused("終了を頼めませんでした。")
            }
        }
    }
}
