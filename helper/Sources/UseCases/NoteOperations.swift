import Domain
import Ports


public struct NoteAppend: ToolOperation {
    public let toolName = "note_append"
    private let notes: Notes

    public init(notes: Notes) { self.notes = notes }

    public func target(_ args: [String: String]) -> String? { "\(args["text"]?.count ?? 0)文字 → \(args["note"] ?? "?")" }

    public func prepare(_ args: [String: String]) -> Prepared {
        guard let text = args["text"], NoteRules.isWritable(text) else { return .refused(NoteRules.badText) }
        switch NoteRules.find(args, in: notes) {
        case .refused(let reason): return .refused(reason)
        case .note(let note):
            guard note.isPlain else { return .refused(NoteRules.fragile) }
            let question = Question(
                title: "「\(NoteFolders.shown(note.folder))」の「\(args["note"] ?? "")」の最後に、これを足すね。合ってる？",
                body: text, note: NoteRules.sync)
            return .ready(question) {
                NoteRules.ifUnchanged(note, args, in: notes) {
                    NoteRules.reply(notes.append(text, to: note), done: "メモに書き足しました。")
                }
            }
        }
    }
}

public struct NoteEdit: ToolOperation {
    public let toolName = "note_edit"
    private let notes: Notes

    public init(notes: Notes) { self.notes = notes }

    public func target(_ args: [String: String]) -> String? { args["note"] }

    public func prepare(_ args: [String: String]) -> Prepared {
        guard let from = args["from"], let to = args["to"], NoteRules.isWritable(from), NoteRules.isWritable(to),
              !(from + to).contains(where: \.isNewline)
        else { return .refused("直す前と後の言葉は、空でない1行で指定してください。") }
        switch NoteRules.find(args, in: notes) {
        case .refused(let reason): return .refused(reason)
        case .note(let note):
            guard note.isPlain else { return .refused(NoteRules.fragile) }
            let question = Question(
                title: "「\(NoteFolders.shown(note.folder))」の「\(args["note"] ?? "")」を、こう直すね。合ってる？",
                body: "直す前：\(from)\n直した後：\(to)", note: NoteRules.sync)
            return .ready(question) {
                NoteRules.ifUnchanged(note, args, in: notes) {
                    NoteRules.reply(notes.replace(from, with: to, in: note), done: "メモを直しました。")
                }
            }
        }
    }
}

public struct NoteDelete: ToolOperation {
    public let toolName = "note_delete"
    private let notes: Notes

    public init(notes: Notes) { self.notes = notes }

    public func target(_ args: [String: String]) -> String? { args["note"] }

    public func prepare(_ args: [String: String]) -> Prepared {
        switch NoteRules.find(args, in: notes) {
        case .refused(let reason): return .refused(reason)
        case .note(let note):
            let question = Question(
                title: "「\(NoteFolders.shown(note.folder))」の「\(args["note"] ?? "")」を消すね。本当に消していい？",
                body: note.text,
                note: "「最近削除した項目」に移ります。しばらくの間は、メモアプリで戻せます。")
            return .ready(question) {
                NoteRules.ifUnchanged(note, args, in: notes) {
                    NoteRules.reply(notes.delete(note), done: "メモを消しました。「最近削除した項目」から戻せます。")
                }
            }
        }
    }
}

public struct NoteRead: ToolOperation {
    public let toolName = "note_read"
    private let notes: Notes
    private let maxLength = 10_000

    public init(notes: Notes) { self.notes = notes }

    public func target(_ args: [String: String]) -> String? { args["note"] }

    public func prepare(_ args: [String: String]) -> Prepared {
        switch NoteRules.find(args, in: notes) {
        case .refused(let reason): return .refused(reason)
        case .note(let note):
            guard note.text.count <= maxLength else { return .refused("長すぎるので読みません（10000文字まで）。") }
            let question = Question(
                title: "「\(NoteFolders.shown(note.folder))」の「\(args["note"] ?? "")」を、Claudeに読ませるね。合ってる？",
                body: note.text, note: "この全文が、Claudeのサーバーに送られます。キーやパスワードらしい文字は伏せますが、見逃すこともあります。")
            // 見せた文章をそのまま渡す。読み直さない。
            return .ready(question) { .done(["text": note.text]) }
        }
    }
}

public struct NoteSearch: ToolOperation {
    public let toolName = "note_search"
    private let notes: Notes
    private let limit = 20

    public init(notes: Notes) { self.notes = notes }

    public func target(_ args: [String: String]) -> String? { args["word"] }

    public func prepare(_ args: [String: String]) -> Prepared {
        guard let word = args["word"], NoteRules.isWritable(word) else { return .refused("探す言葉がありません。") }
        return .ready(nil) {
            let all: [NoteName]
            switch notes.search(word) {
            case .found(let names): all = names
            case .notAllowed: return .refused(NoteRules.permission)
            case .failed(let code): return .refused("メモを探せませんでした（番号 \(code)）。")
            }
            let hits = all.filter { !NoteFolders.isBlocked($0.folder) }
            return .done([
                "count": String(hits.count),
                "notes": hits.prefix(limit).map { "\($0.title)（\(NoteFolders.shown($0.folder))）" }.joined(separator: "\n"),
            ])
        }
    }
}

/// 画面で開くだけで、中身はAIに返さない。だから「パスワード」フォルダも開ける。
public struct NoteFolderOpen: ToolOperation {
    public let toolName = "note_folder_open"
    private let notes: Notes

    public init(notes: Notes) { self.notes = notes }

    public func target(_ args: [String: String]) -> String? { args["folder"] }

    public func prepare(_ args: [String: String]) -> Prepared {
        guard let folder = args["folder"], NoteRules.isWritable(folder) else { return .refused("フォルダの名前がありません。") }
        return .ready(nil) {
            var result = notes.openFolder(folder)
            if result == .folderMissing, let other = NoteFolders.nameInScript(folder) {
                result = notes.openFolder(other)
            }
            return NoteRules.reply(result, done: "メモアプリでフォルダを開きました。")
        }
    }
}
