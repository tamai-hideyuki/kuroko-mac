import Domain
import Ports

/// メモの道具に共通の決まり
enum NoteRules {
    static let badText = "文章が空か、長すぎます（5000文字まで）。"
    static let blockedFolder = "そのフォルダは扱いません。"
    static let sync = "iCloudの同期がオンなら、iCloudにも送られます。"
    static let fragile = "箇条書き・表・画像などがあり、書き換えると崩れるおそれがあるので、やめました。"
    static let permission =
        "メモを操作する許可がありません。本人に、システム設定の「オートメーション」で KurokoHelper のメモをオンにしてもらってください。"

    static func isWritable(_ text: String) -> Bool {
        text.count <= 5000 && text.contains { !$0.isWhitespace }
    }

    /// 標準のフォルダが見つからないのは、名前が違うだけとみて、既定の場所に入れる
    static func create(_ text: String, in folder: String?, with notes: Notes) -> Reply {
        var result = notes.create(text, in: folder)
        if result == .folderMissing, folder == NoteFolders.standard { result = notes.create(text, in: nil) }
        return reply(result, done: "メモを作りました。")
    }

    static func reply(_ result: NoteResult, done: String) -> Reply {
        switch result {
        case .done: return .done(done)
        case .folderMissing: return .refused("その名前のフォルダが見つからないので、やめました。")
        case .folderAmbiguous: return .refused("同じ名前のフォルダが2つ以上あるので、やめました。")
        case .notOnePlace: return .refused("その言葉が、ちょうど1か所には見つからないので、やめました。")
        case .notAllowed: return .refused(permission)
        case .failed(let code): return .refused("メモアプリでうまくいきませんでした（番号 \(code)）。変わったかどうかは分かりません。")
        }
    }

    enum Lookup { case note(FoundNote), refused(String) }

    /// 題名で1件に絞る。扱わないフォルダとロックされたメモは断る。
    static func find(_ args: [String: String], in notes: Notes) -> Lookup {
        guard let title = args["note"], !title.isEmpty else { return .refused("メモの題名がありません。") }
        // 標準のフォルダは別の名前になりうるので、全体から探す
        let folder = args["folder"] == NoteFolders.standard ? nil : args["folder"]
        if let folder, NoteFolders.isBlocked(folder) { return .refused(blockedFolder) }

        switch notes.find(title, in: folder) {
        case .found(let note):
            if NoteFolders.isBlocked(note.folder) { return .refused(blockedFolder) }
            if note.isLocked { return .refused("ロックされたメモなので、扱いません。") }
            return .note(note)
        case .missing: return .refused("その題名のメモは見つかりませんでした。")
        case .ambiguous: return .refused("同じ題名のメモが2つ以上あるので、やめました（最近削除した項目も数えます）。")
        case .notAllowed: return .refused(permission)
        case .failed(let code): return .refused("メモを調べられませんでした（番号 \(code)）。")
        }
    }

    /// 確認の間にメモが変わっていたら、見せた内容とずれるので動かさない
    static func ifUnchanged(
        _ note: FoundNote, _ args: [String: String], in notes: Notes, _ action: () -> Reply
    ) -> Reply {
        guard case .note(let now) = find(args, in: notes), now == note
        else { return .refused("確認の間にメモが変わったので、やめました。") }
        return action()
    }
}
