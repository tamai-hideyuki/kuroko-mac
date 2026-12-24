import Domain
import Ports

public struct NoteCreate: ToolOperation {
    public let toolName = "note_create"
    private let notes: Notes

    public init(notes: Notes) { self.notes = notes }

    /// 本文は記録に残さず、長さだけにする
    public func target(_ args: [String: String]) -> String? {
        "\(args["text"]?.count ?? 0)文字" + (args["folder"].map { " → \($0)" } ?? "")
    }

    public func prepare(_ args: [String: String]) -> Prepared {
        guard let text = args["text"], NoteRules.isWritable(text) else { return .refused(NoteRules.badText) }
        let folder = args["folder"]
        if let folder, folder.isEmpty || NoteFolders.isBlocked(folder) { return .refused(NoteRules.blockedFolder) }

        let question = Question(
            title: folder.map { "このメモを「\($0)」フォルダに作るね。合ってる？" } ?? "このメモを作るね。合ってる？",
            body: text,
            note: (folder == nil ? "メモアプリの既定の場所に保存します。" : "") + NoteRules.sync
        )
        return .ready(question) {
            NoteRules.create(text, in: folder, with: notes)
        }
    }
}
