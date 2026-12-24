/// 小窓が外から見たもの
public struct Sight {
    public var claudeApp: Bool
    public var server: Bool
    public var helper: Bool
    public var stopped: Bool
    public var changed: Bool
    /// 記録の最後の1行
    public var last: LogEntry?
    /// 最後の1行が、今のヘルパーが起動した後のものか
    public var lastIsCurrent: Bool
    /// 最後の1行が書かれてからの秒数
    public var sinceLast: Double

    public init(
        claudeApp: Bool, server: Bool, helper: Bool, stopped: Bool, changed: Bool, last: LogEntry?, lastIsCurrent: Bool,
        sinceLast: Double
    ) {
        self.claudeApp = claudeApp
        self.server = server
        self.helper = helper
        self.stopped = stopped
        self.changed = changed
        self.last = last
        self.lastIsCurrent = lastIsCurrent
        self.sinceLast = sinceLast
    }
}

/// 小窓に出すもの。画面に出しっぱなしになるので、メモの題名やサイト名は出さない。
public struct WindowStatus: Equatable {
    public enum Lamp { case good, rest, bad }
    /// 舞台の場面
    public enum Scene { case wait, work, ask, done, stop, cut, down }

    public let claude: Lamp
    public let server: Lamp
    public let kuroko: Lamp
    public let title: String
    public let now: String
    public let next: String
    public let scene: Scene

    public init(_ sight: Sight) {
        // 始めた行が最後なら、まだ終わっていない。頼みは1件ずつなので、最後の行だけ見ればよい
        let working = sight.lastIsCurrent && sight.last?.event == "start"

        claude = sight.claudeApp ? .good : .bad
        server = sight.server ? .good : .bad
        kuroko = !sight.helper ? .bad : sight.stopped || sight.changed ? .rest : .good

        let justEnded = sight.lastIsCurrent && sight.sinceLast < 4

        let words: (title: String, now: String, next: String)
        if !sight.helper {
            scene = .down
            words = ("倒れています", "黒子が動いていません", "KurokoHelperを開くと戻ります")
        } else if sight.stopped {
            scene = .stop
            words = ("お休み中", "黒子は止まっています", "解除は、メニューバーの「停」から")
        } else if sight.changed {
            scene = .ask
            words = ("確かめてください", "黒子の部品が変わっています", "メニューバーの「変」から確かめられます")
        } else if !sight.claudeApp {
            scene = .cut
            words = ("糸が切れました", "Claudeアプリが閉じています", "アプリを開くとつながります")
        } else if !sight.server {
            scene = .cut
            words = ("糸が切れました", "MCPサーバーが動いていません", "Claudeアプリを開き直してください")
        } else if working, let last = sight.last {
            scene = .work
            words = ("動いています", "作業中：\(Self.name(last.tool))", "終わるまでお待ちください")
        } else if justEnded, let last = sight.last, last.event == "done" {
            scene = .done
            words = ("終わりました", Self.name(last.tool), "ほかにもあれば、どうぞ")
        } else {
            scene = .wait
            let last = sight.last.map { "前回 \($0.time) \(Self.name($0.tool))：\(Self.results[$0.event] ?? $0.event)" }
            words = ("控えています", "声がかかるのを待っています", last ?? "まだ何も頼まれていません")
        }
        title = words.title
        now = words.now
        next = words.next
    }

    private static let results = [
        "start": "終わった記録なし", "done": "終わった", "failed": "うまくいかなかった", "refused": "断った",
        "answered": "候補を返した", "stopped": "止めた", "released": "解除した", "accepted": "確かめた",
    ]

    private static func name(_ tool: String) -> String { names[tool] ?? "頼まれたことをする" }

    /// 道具の名前 → 小窓での呼び方
    static let names = [
        "frontmost_get": "前のアプリを見る", "app_open": "アプリを開く", "app_quit": "アプリを終える",
        "space_switch": "デスクトップを移る", "note_create": "メモを作る", "note_append": "メモに書き足す",
        "note_search": "メモを探す", "note_read": "メモを読む", "note_edit": "メモを直す", "note_delete": "メモを消す",
        "note_folder_open": "フォルダを開く", "note_open": "メモを出す", "clipboard_to_note": "コピーをメモに貼る",
        "browser_open_url": "ページを開く", "browser_search": "検索する", "tab_focus": "タブを出す",
        "tab_close": "タブを閉じる", "stop_all": "全部止める", "network_speed": "回線の速さを測る",
        "action_log_read": "記録を読む", "kill_switch": "停止の切り替えをする", "config_tamper_watch": "部品を確かめる",
    ]

    /// 小窓での呼び方がない道具
    public static func unnamed(in catalog: [Tool]) -> [String] { catalog.map(\.name).filter { names[$0] == nil } }
}
