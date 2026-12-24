import Domain
import Ports

/// 言葉でメモを探し、画面に出す。返すのは題名とフォルダ名だけ。
public struct NoteOpen: ToolOperation {
    public let toolName = "note_open"
    private let notes: Notes
    private let limit = 10

    public init(notes: Notes) { self.notes = notes }

    public func target(_ args: [String: String]) -> String? { args["word"] }

    public func prepare(_ args: [String: String]) -> Prepared {
        guard let word = args["word"], NoteRules.isWritable(word) else { return .refused("探す言葉がありません。") }

        var place = "題名"
        var result = notes.search(word)
        if case .found(let all) = result, Self.allowed(all).isEmpty {
            place = "本文"
            result = notes.searchBody(word)
        }
        switch result {
        case .notAllowed: return .refused(NoteRules.permission)
        case .failed(let code): return .refused("メモを探せませんでした（番号 \(code)）。")
        case .found(let all): return choose(Self.allowed(all), word, args["number"], foundIn: place)
        }
    }

    private func choose(_ hits: [NoteName], _ word: String, _ number: String?, foundIn place: String) -> Prepared {
        if hits.isEmpty { return .refused("題名にも本文にも、その言葉のあるメモは見つかりませんでした。") }

        let exact = hits.filter { $0.title == word }
        let note: NoteName
        if let number {
            guard let n = Int(number), (1...hits.count).contains(n) else { return .refused("その番号のメモはありません。") }
            note = hits[n - 1]
        } else if hits.count == 1 {
            note = hits[0]
        } else if exact.count == 1 {
            note = exact[0]
        } else {
            let list = hits.prefix(limit).enumerated().map { "\($0 + 1). \(Self.label($1))" }
            return .answer(.done([
                "result": "2つ以上あるので、まだ開いていません",
                "foundIn": place,
                "count": String(hits.count),
                "notes": list.joined(separator: "\n"),
            ]))
        }

        return .ready(nil) {
            let shown = notes.show(note)
            guard shown == .done else { return NoteRules.reply(shown, done: "") }
            return .done(["result": "画面に出しました", "foundIn": place, "note": Self.label(note)])
        }
    }

    private static func allowed(_ all: [NoteName]) -> [NoteName] { all.filter { !NoteFolders.isBlocked($0.folder) } }

    private static func label(_ note: NoteName) -> String { "\(note.title)（\(NoteFolders.shown(note.folder))）" }
}
