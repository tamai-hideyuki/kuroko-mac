import Domain
import Ports

/// コピーした文字をメモに貼る。中身は、返事にも記録にも出さない。
public struct ClipboardToNote: ToolOperation {
    public let toolName = "clipboard_to_note"
    private let clipboard: Clipboard
    private let notes: Notes

    public init(clipboard: Clipboard, notes: Notes) {
        self.clipboard = clipboard
        self.notes = notes
    }

    public func target(_ args: [String: String]) -> String? { args["note"] ?? args["folder"] }

    public func prepare(_ args: [String: String]) -> Prepared {
        let folder = args["folder"]
        if let folder, folder.isEmpty || NoteFolders.isBlocked(folder) { return .refused(NoteRules.blockedFolder) }

        let existing: FoundNote?
        if args["note"] != nil {
            switch NoteRules.find(args, in: notes) {
            case .refused(let reason): return .refused(reason)
            case .note(let note):
                guard note.isPlain else { return .refused(NoteRules.fragile) }
                existing = note
            }
        } else {
            existing = nil
        }

        // 断る時は、中身を読まない
        let copy = clipboard.latest()
        if copy.isMarkedSecret || copy.sources.contains(where: SecretApps.contains) {
            return .refused("パスワードなど、秘密のコピーかもしれないので扱いません。")
        }
        if copy.sources.isEmpty {
            return .refused("どのアプリでコピーしたか分からないので扱いません。本人に、Macでもう一度コピーしてもらってください。")
        }
        guard let text = clipboard.text(of: copy) else { return .refused("クリップボードに文字がないか、途中で変わりました。") }
        guard NoteRules.isWritable(text) else { return .refused(NoteRules.badText) }

        let warning = Redactor.redact(text) == text ? "" : "⚠️ キーやパスワードらしい文字が入っています。\n"
        let place = existing.map { "「\(NoteFolders.shown($0.folder))」の「\(args["note"] ?? "")」の最後" }
            ?? (folder.map { "「\($0)」フォルダの" } ?? "") + "新しいメモ"
        let question = Question(
            title: "コピーしたこの文字を、\(place)に貼るね。合ってる？",
            body: text,
            note: warning + "中身はClaudeに送りません。" + NoteRules.sync)
        return .ready(question) {
            guard let existing else { return NoteRules.create(text, in: folder, with: notes) }
            return NoteRules.ifUnchanged(existing, args, in: notes) {
                // 続けて貼った時に切れ目が分かるよう、1行あける
                NoteRules.reply(notes.append("\n" + text, to: existing), done: "メモに書き足しました。")
            }
        }
    }
}
