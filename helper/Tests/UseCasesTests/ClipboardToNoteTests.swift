import Domain
import Ports
import UseCases
import XCTest

private final class FakeClipboard: Clipboard {
    var copy = Copy(id: 1, sources: ["com.tinyspeck.slackmacgap"], isMarkedSecret: false)
    var content: String? = "投稿の文章"
    var readCount = 0
    func latest() -> Copy { copy }
    func text(of copy: Copy) -> String? {
        readCount += 1
        return content
    }
}

final class ClipboardToNoteTests: XCTestCase {
    private let clipboard = FakeClipboard()
    private let notes = FakeNotes()

    private func prepare(_ args: [String: String] = [:]) -> Prepared {
        ClipboardToNote(clipboard: clipboard, notes: notes).prepare(args)
    }

    private func assertRefused(_ args: [String: String] = [:], line: UInt = #line) {
        guard case .refused = prepare(args) else { return XCTFail("断っていない", line: line) }
        XCTAssertEqual(notes.created, [], line: line)
    }

    func test全文を見せてOKの後に同じ文字を貼り返事には出さない() {
        guard case .ready(let question?, let action) = prepare(["folder": "仕事"]) else { return XCTFail("確認がない") }
        XCTAssertEqual(question.body, "投稿の文章")
        XCTAssertEqual(notes.created, [])
        clipboard.content = "確認の間に変わった文字"
        XCTAssertEqual(action(), .done("メモを作りました。"))
        XCTAssertEqual(notes.created, ["投稿の文章"])
        XCTAssertEqual(notes.folders, ["仕事"])
    }

    func test今あるメモの最後に1行あけて足す() {
        notes.lookup = sampleNote()
        guard case .ready(let question?, let action) = prepare(["note": "テストメモ"]) else { return XCTFail("確認がない") }
        XCTAssertTrue(question.title.contains("「メモ」の「テストメモ」の最後"))
        XCTAssertEqual(question.body, "投稿の文章")
        XCTAssertEqual(action(), .done("メモに書き足しました。"))
        XCTAssertEqual(notes.changes, ["append \n投稿の文章"])
        XCTAssertEqual(notes.created, [])
    }

    func test足す先がない時や崩れる時は新しく作らず断る() {
        for lookup in [NoteLookup.missing, .ambiguous, sampleNote(folder: "パスワード"), sampleNote(locked: true), sampleNote(html: "<ul><li>a</li></ul>")] {
            notes.lookup = lookup
            assertRefused(["note": "テストメモ"])
        }
        XCTAssertEqual(clipboard.readCount, 0)
    }

    func test確認の間に足す先が変わったら足さない() {
        notes.lookup = sampleNote()
        guard case .ready(_, let action) = prepare(["note": "テストメモ"]) else { return XCTFail("確認がない") }
        notes.lookup = sampleNote(text: "変わった")
        XCTAssertFalse(action().ok)
        XCTAssertEqual(notes.changes, [])
    }

    func test秘密かもしれないコピーは中身を読まずに断る() {
        for source in ["com.apple.Passwords", "com.apple.Passwords.MenuBarExtra", "com.1password.1password"] {
            clipboard.copy = Copy(id: 1, sources: ["com.apple.Safari", source], isMarkedSecret: false)
            assertRefused()
        }
        clipboard.copy = Copy(id: 1, sources: ["com.apple.Safari"], isMarkedSecret: true)
        assertRefused()
        clipboard.copy = Copy(id: 1, sources: [], isMarkedSecret: false)
        assertRefused()
        XCTAssertEqual(clipboard.readCount, 0)
    }

    func test文字がない時と扱わないフォルダは断る() {
        assertRefused(["folder": "パスワード"])
        clipboard.content = nil
        assertRefused()
        clipboard.content = String(repeating: "あ", count: 5001)
        assertRefused()
    }

    func testキーらしい文字があれば確認で知らせる() {
        clipboard.content = "token=abc123"
        guard case .ready(let question?, _) = prepare() else { return XCTFail("確認がない") }
        XCTAssertTrue(question.note.contains("⚠️"))
        XCTAssertEqual(question.body, "token=abc123")
    }
}

final class CopyTrackerTests: XCTestCase {
    private var tracker = CopyTracker(id: 1, front: "slack", at: 0)

    func test起動前のコピーは分からない() {
        tracker.observe(id: 1, front: "slack", at: 0.5)
        XCTAssertEqual(tracker.sources, [])
    }

    func testコピーした時のアプリを覚え後で移っても変えない() {
        tracker.observe(id: 2, front: "slack", at: 0.5)
        tracker.observe(id: 2, front: "notes", at: 1)
        XCTAssertEqual(tracker.sources, ["slack"])
    }

    func testコピーしてすぐ移ったら両方を候補にする() {
        tracker.observe(id: 2, front: "notes", at: 0.3)
        XCTAssertEqual(tracker.sources, ["slack", "notes"])
    }

    func test見ていない間のコピーは分からない() {
        tracker.observe(id: 2, front: "slack", at: 0.5)
        tracker.observe(id: 3, front: "slack", at: 10)
        XCTAssertEqual(tracker.sources, [])
        tracker.observe(id: 4, front: nil, at: 10.5)
        XCTAssertEqual(tracker.sources, [])
    }
}
