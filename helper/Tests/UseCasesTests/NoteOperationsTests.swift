import Domain
import Ports
import UseCases
import XCTest

final class NoteOperationsTests: XCTestCase {
    private let notes = FakeNotes()
    private let args = ["note": "テストメモ", "text": "追記", "from": "牛乳", "to": "豆乳"]

    private var changing: [ToolOperation] { [NoteAppend(notes: notes), NoteEdit(notes: notes), NoteDelete(notes: notes)] }

    func test書き足す直す消すができる() {
        notes.lookup = sampleNote()
        for operation in changing { XCTAssertTrue(operation.run(args).ok) }
        XCTAssertEqual(notes.changes, ["append 追記", "牛乳→豆乳", "delete x"])
    }

    func test扱わない相手や1件に決まらない相手は全部断る() {
        let bad = [
            sampleNote(folder: "パスワード"), sampleNote(folder: "最近削除した項目"), sampleNote(locked: true),
            .missing, .ambiguous, .failed(-1700),
        ]
        for lookup in bad {
            notes.lookup = lookup
            for operation in changing + [NoteRead(notes: notes)] { XCTAssertFalse(operation.run(args).ok) }
        }
        XCTAssertEqual(notes.changes, [])
    }

    func test崩れるおそれのあるメモは書き換えないが読める() {
        for html in ["<ul><li>b</li></ul>", "<img src=\"x\">", "<table></table>"] {
            notes.lookup = sampleNote(html: html)
            XCTAssertFalse(NoteAppend(notes: notes).run(args).ok)
            XCTAssertFalse(NoteEdit(notes: notes).run(args).ok)
            XCTAssertTrue(NoteRead(notes: notes).run(args).ok)
        }
        XCTAssertEqual(notes.changes, [])
    }

    func test読む時は見せた文章と同じものを返す() {
        notes.lookup = sampleNote(text: "中身")
        guard case .ready(let question, let action) = NoteRead(notes: notes).prepare(args) else { return XCTFail("断られた") }
        XCTAssertEqual(question?.body, "中身")
        XCTAssertEqual(action(), .done(["text": "中身"]))
    }

    func test標準のメモフォルダは全体から探す() {
        notes.lookup = sampleNote()
        _ = NoteRead(notes: notes).prepare(args.merging(["folder": "メモ"]) { $1 })
        _ = NoteRead(notes: notes).prepare(args.merging(["folder": "仕事"]) { $1 })
        XCTAssertEqual(notes.searched, [nil, "仕事"])
    }

    func test探した結果から扱わないフォルダを除く() {
        notes.names = [NoteName(title: "買い物", folder: "仕事"), NoteName(title: "銀行", folder: "パスワード")]
        XCTAssertEqual(NoteSearch(notes: notes).run(["word": "い"]), .done(["count": "1", "notes": "買い物（仕事）"]))
    }

    func testフォルダを開く画面と内部で名前が違えば内部の名前でも探す() {
        notes.missingFolders = ["メモ", "最近削除した項目", "ない"]
        XCTAssertTrue(NoteFolderOpen(notes: notes).run(["folder": "仕事"]).ok)
        XCTAssertTrue(NoteFolderOpen(notes: notes).run(["folder": "メモ"]).ok)
        XCTAssertTrue(NoteFolderOpen(notes: notes).run(["folder": "最近削除した項目"]).ok)
        XCTAssertFalse(NoteFolderOpen(notes: notes).run(["folder": "ない"]).ok)
        XCTAssertEqual(notes.changes, ["open 仕事", "open Notes", "open Recently Deleted"])
    }

    func test標準のフォルダは画面と同じ名前で見せる() {
        notes.names = [NoteName(title: "買い物", folder: "Notes")]
        XCTAssertEqual(NoteSearch(notes: notes).run(["word": "い"]), .done(["count": "1", "notes": "買い物（メモ）"]))
    }
}
