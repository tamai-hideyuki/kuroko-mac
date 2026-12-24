import Domain
import Ports

final class FakeNotes: Notes {
    var lookup: NoteLookup = .missing
    var names: [NoteName] = []
    var bodyNames: [NoteName] = []
    var missingFolders: Set<String> = []
    var created: [String] = []
    var folders: [String?] = []
    var searched: [String?] = []
    var changes: [String] = []

    func create(_ text: String, in folder: String?) -> NoteResult {
        folders.append(folder)
        if let folder, missingFolders.contains(folder) { return .folderMissing }
        created.append(text)
        return .done
    }
    func find(_ title: String, in folder: String?) -> NoteLookup {
        searched.append(folder)
        return lookup
    }
    func search(_ word: String) -> NoteSearchResult { .found(names) }
    func searchBody(_ word: String) -> NoteSearchResult { .found(bodyNames) }
    func show(_ note: NoteName) -> NoteResult { change("show \(note.id)") }
    func openFolder(_ name: String) -> NoteResult {
        missingFolders.contains(name) ? .folderMissing : change("open \(name)")
    }
    func append(_ text: String, to note: FoundNote) -> NoteResult { change("append \(text)") }
    func replace(_ from: String, with to: String, in note: FoundNote) -> NoteResult { change("\(from)→\(to)") }
    func delete(_ note: FoundNote) -> NoteResult { change("delete \(note.id)") }

    private func change(_ what: String) -> NoteResult {
        changes.append(what)
        return .done
    }
}

func sampleNote(
    folder: String = "Notes", html: String = "<div><h1>テストメモ</h1></div>", text: String = "テストメモ", locked: Bool = false
) -> NoteLookup {
    .found(FoundNote(id: "x", folder: folder, html: html, text: text, isLocked: locked))
}
