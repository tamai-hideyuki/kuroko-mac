import Domain

public protocol FrontmostApp {
    func current() -> App?
}

public protocol InstalledApps {
    func all() -> [InstalledApp]
}

public protocol AppOpener {
    /// macOSが受け付ければ true。前に出たかどうかまでは分からない。
    func open(_ app: InstalledApp) -> Bool
}

public protocol RunningApps {
    func all() -> [RunningApp]
    /// 普通の終了を頼み、少し待つ。強制終了はしない
    func quit(_ app: RunningApp) -> QuitResult
}

/// stillRunning は、保存の確認などで、まだ動いている時
public enum QuitResult { case done, stillRunning, failed }

public protocol WebOpener {
    /// browser が nil なら、いつものブラウザで開く。macOSが受け付ければ true
    func open(_ address: WebAddress, with browser: InstalledApp?) -> Bool
    /// このMacで、Webページを開けるアプリ
    func browsers() -> [InstalledApp]
}

/// 本人がOKしたことのあるサイト
public protocol KnownHosts {
    func contains(_ host: String) -> Bool
    func add(_ host: String)
}

public protocol Tabs {
    /// 動いているブラウザのタブ。browser が nil なら全部のブラウザ
    func list(in browser: String?) -> TabList
    /// 今見ているタブ。browser が nil なら、いちばん前にあるブラウザ
    func current(in browser: String?) -> TabList
    /// 見つけた時と同じページなら、前に出す
    func focus(_ tab: Tab) -> TabResult
    /// 見つけた時と同じページなら、閉じる
    func close(_ tab: Tab) -> TabResult
}

public enum TabList { case found([Tab]), notRunning, notAllowed, failed(Int) }

/// stillOpen は、閉じるよう頼んだのに残っている時
public enum TabResult { case done, changed, stillOpen, notAllowed, failed(Int) }

public protocol SpeedMeter {
    /// 終わるまで待つ。その間も shouldStop を見続け、true になったらやめる
    func measure(shouldStop: () -> Bool) -> SpeedResult
}

/// 速さは「115.9 Mbps」のような、単位つきの文字
public enum SpeedResult: Equatable { case measured(down: String, up: String), stopped, timedOut, failed }

public protocol SpaceSwitcher {
    func isAllowed() -> Bool
    /// 画面ごとに別々に動く設定か
    func movesScreensSeparately() -> Bool
    func screens() -> [Screen]
    /// キーを送るだけ。動いたかどうかは分からない。screen が nil なら、カーソルのある画面
    func move(_ direction: Direction, on screen: Screen?)
}

public protocol Approver {
    /// 本人がOKを押した時だけ true。断った時も、答えがない時も、頼んだ相手が待つのをやめた時も false。
    /// secondsLeft は、頼んだ相手があと何秒待つか。0以下なら、もう待っていない
    func ask(_ question: Question, secondsLeft: @escaping () -> Double) -> Bool
}

public protocol Notes {
    /// folder が nil なら、メモアプリの既定の場所
    func create(_ text: String, in folder: String?) -> NoteResult
    /// folder が nil なら、全部のフォルダから探す
    func find(_ title: String, in folder: String?) -> NoteLookup
    /// 題名に言葉を含むメモ
    func search(_ word: String) -> NoteSearchResult
    /// 本文に言葉を含むメモ。扱わないフォルダは、中を見ない
    func searchBody(_ word: String) -> NoteSearchResult
    /// メモアプリを前に出し、メモを画面に出す
    func show(_ note: NoteName) -> NoteResult
    /// メモアプリを前に出し、フォルダを画面で開く
    func openFolder(_ name: String) -> NoteResult
    func append(_ text: String, to note: FoundNote) -> NoteResult
    /// 1か所だけに見つかった時に直す
    func replace(_ from: String, with to: String, in note: FoundNote) -> NoteResult
    /// 「最近削除した項目」に移す
    func delete(_ note: FoundNote) -> NoteResult
}

public protocol Clipboard {
    /// 今クリップボードにあるもの。中身には触れない
    func latest() -> Copy
    /// その時から変わっていなければ、文字を返す
    func text(of copy: Copy) -> String?
}

/// failed の値は、メモアプリが返したエラー番号
public enum NoteResult: Equatable { case done, folderMissing, folderAmbiguous, notOnePlace, notAllowed, failed(Int) }

public enum NoteSearchResult { case found([NoteName]), notAllowed, failed(Int) }

public enum NoteLookup: Equatable { case found(FoundNote), missing, ambiguous, notAllowed, failed(Int) }

/// 全操作の停止。解除は本人だけなので、ここには置かない
public protocol StopSwitch {
    func isStopped() -> Bool
    func stop()
}

/// kuroko自身の部品と設定が、本人の確かめた時のままか
public protocol Integrity {
    /// 変わったものの名前。空なら変わっていない
    func changes() -> [String]
}

public protocol ScreenLock {
    func isLocked() -> Bool
}

public protocol ActionLogReader {
    /// 古い順。長い記録なら、終わりの方だけ。読めなければ nil
    func entries() -> [LogEntry]?
}

public protocol ActionLog {
    /// 書けなければ投げる。記録できない時は実行しない。
    func write(tool: String, target: String?, event: String) throws
}
