import Domain
import Foundation
import Ports

public struct NotesApp: Notes {
    public init() {}

    public func create(_ text: String, in folder: String?) -> NoteResult { result(of: Self.script(text, in: folder)) }

    public func openFolder(_ name: String) -> NoteResult {
        result(of: """
        tell application "Notes"
            set found to every folder whose name is \(AppleScript.literal(name))
            if (count of found) is 0 then return "missing"
            if (count of found) > 1 then return "ambiguous"
            activate
            show (item 1 of found)
        end tell
        return "done"
        """)
    }

    private func result(of source: String) -> NoteResult {
        switch AppleScript.run(source) {
        case .notAllowed: return .notAllowed
        case .failed(let code): return .failed(code)
        case .answer(let answer):
            switch answer.stringValue {
            case "done": return .done
            case "missing": return .folderMissing
            case "ambiguous": return .folderAmbiguous
            default: return .failed(0)
            }
        }
    }

    public func find(_ title: String, in folder: String?) -> NoteLookup {
        switch AppleScript.run(Self.findScript(title, in: folder)) {
        case .notAllowed: return .notAllowed
        case .failed(let code): return .failed(code)
        case .answer(let answer):
            switch answer.stringValue {
            case "missing": return .missing
            case "ambiguous": return .ambiguous
            default: break
            }
            guard answer.numberOfItems == 5,
                  let id = answer.atIndex(1)?.stringValue,
                  let folder = answer.atIndex(2)?.stringValue,
                  let html = answer.atIndex(3)?.stringValue,
                  let text = answer.atIndex(4)?.stringValue,
                  let locked = answer.atIndex(5)?.stringValue
            else { return .failed(0) }
            return .found(FoundNote(id: id, folder: folder, html: html, text: text, isLocked: locked != "no"))
        }
    }

    public func search(_ word: String) -> NoteSearchResult {
        let source = """
        \(Self.folderNameHandler)
        tell application "Notes" to set found to every note whose name contains \(AppleScript.literal(word))
        set hits to {}
        repeat with entry in found
            set oneNote to contents of entry
            tell application "Notes" to set noteTitle to (name of oneNote) as text
            tell application "Notes" to set noteID to (id of oneNote) as text
            set end of hits to {noteID, noteTitle, folderName(oneNote)}
        end repeat
        return hits
        """
        return names(of: source)
    }

    public func searchBody(_ word: String) -> NoteSearchResult { names(of: Self.bodyScript(word)) }

    public static func bodyScript(_ word: String) -> String {
        """
        set hits to {}
        with timeout of 60 seconds
            tell application "Notes"
                repeat with entry in folders
                    set oneFolder to contents of entry
                    set boxName to (name of oneFolder) as text
                    if {\(NoteFolders.blocked.map(AppleScript.literal).joined(separator: ", "))} does not contain boxName then
                        repeat with hit in (every note of oneFolder whose plaintext contains \(AppleScript.literal(word)))
                            set oneNote to contents of hit
                            set end of hits to {(id of oneNote) as text, (name of oneNote) as text, boxName}
                        end repeat
                    end if
                end repeat
            end tell
        end timeout
        return hits
        """
    }

    public func show(_ note: NoteName) -> NoteResult {
        result(of: """
        tell application "Notes"
            activate
            show note id \(AppleScript.literal(note.id))
        end tell
        return "done"
        """)
    }

    private func names(of source: String) -> NoteSearchResult {
        switch AppleScript.run(source) {
        case .notAllowed: return .notAllowed
        case .failed(let code): return .failed(code)
        case .answer(let answer):
            return .found(answer.items.compactMap { hit in
                guard let id = hit.atIndex(1)?.stringValue,
                      let title = hit.atIndex(2)?.stringValue,
                      let folder = hit.atIndex(3)?.stringValue
                else { return nil }
                return NoteName(id: id, title: title, folder: folder)
            })
        }
    }

    public func append(_ text: String, to note: FoundNote) -> NoteResult {
        change(note, "set body of target to \(AppleScript.literal(note.html + Self.html(text)))")
    }

    public func replace(_ from: String, with to: String, in note: FoundNote) -> NoteResult {
        guard let html = Self.replaceOnce(Self.escape(from), with: Self.escape(to), in: note.html) else { return .notOnePlace }
        return change(note, "set body of target to \(AppleScript.literal(html))")
    }

    public func delete(_ note: FoundNote) -> NoteResult { change(note, "delete target") }

    private func change(_ note: FoundNote, _ command: String) -> NoteResult {
        let source = """
        tell application "Notes"
            set target to note id \(AppleScript.literal(note.id))
            \(command)
            return "ok"
        end tell
        """
        switch AppleScript.run(source) {
        case .answer: return .done
        case .notAllowed: return .notAllowed
        case .failed(let code): return .failed(code)
        }
    }

    /// タグと「&amp;」などの記号の途中は触らず、文字の部分にちょうど1回だけ出てくる時に置き換える
    public static func replaceOnce(_ from: String, with to: String, in html: String) -> String? {
        var inTag = false
        var inSymbol = false
        var hits: [Range<String.Index>] = []
        var index = html.startIndex
        while index < html.endIndex {
            if html[index] == "<" { inTag = true }
            if !inTag, !inSymbol, html[index...].hasPrefix(from) { hits.append(index..<html.index(index, offsetBy: from.count)) }
            if html[index] == ">" { inTag = false }
            if html[index] == "&" { inSymbol = true }
            if html[index] == ";" { inSymbol = false }
            index = html.index(after: index)
        }
        guard hits.count == 1 else { return nil }
        return html.replacingCharacters(in: hits[0], with: to)
    }

    /// 「name of container of メモ」と一息に聞くとエラー -1700 になるので、分けて聞く。
    /// それでも分からなければ、フォルダを1つずつ見て探す。
    private static let folderNameHandler = """
    on folderName(oneNote)
        tell application "Notes"
            try
                set box to container of oneNote
                return (name of box) as text
            end try
            set wanted to id of oneNote
            repeat with oneFolder in folders
                if (id of notes of oneFolder) contains wanted then return (name of oneFolder) as text
            end repeat
        end tell
        error "フォルダが分からない" number 9001
    end folderName
    """

    public static func findScript(_ title: String, in folder: String?) -> String {
        let search = folder.map {
            """
            set found to {}
                repeat with oneFolder in (every folder whose name is \(AppleScript.literal($0)))
                    set found to found & (every note of oneFolder whose name is \(AppleScript.literal(title)))
                end repeat
            """
        } ?? "set found to every note whose name is \(AppleScript.literal(title))"
        return """
        \(folderNameHandler)
        tell application "Notes"
            \(search)
            if (count of found) is 0 then return "missing"
            if (count of found) > 1 then return "ambiguous"
            set oneNote to item 1 of found
            set isLocked to "no"
            if password protected of oneNote then set isLocked to "yes"
            set noteID to (id of oneNote) as text
            set noteBody to (body of oneNote) as text
            set noteText to (plaintext of oneNote) as text
        end tell
        return {noteID, folderName(oneNote), noteBody, noteText, isLocked}
        """
    }

    public static func script(_ text: String, in folder: String?) -> String {
        let note = "with properties {body:\(AppleScript.literal(html(text)))}"
        guard let folder else {
            return """
            tell application "Notes"
                make new note \(note)
                return "done"
            end tell
            """
        }
        return """
        tell application "Notes"
            set found to every folder whose name is \(AppleScript.literal(folder))
            if (count of found) is 0 then return "missing"
            if (count of found) > 1 then return "ambiguous"
            make new note at (item 1 of found) \(note)
            return "done"
        end tell
        """
    }

    /// メモの本文はHTMLなので、記号を文字として扱わせる
    public static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }

    public static func html(_ text: String) -> String {
        escape(text).components(separatedBy: .newlines).map { "<div>\($0.isEmpty ? "<br>" : $0)</div>" }.joined()
    }
}
