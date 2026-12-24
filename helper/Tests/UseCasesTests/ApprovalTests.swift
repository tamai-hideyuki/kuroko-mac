import Domain
import Ports
import UseCases
import XCTest

private final class FakeApprover: Approver {
    var answer = true
    var asked: [Question] = []
    var whileAsking = {}
    func ask(_ question: Question, secondsLeft: @escaping () -> Double) -> Bool {
        asked.append(question)
        whileAsking()
        return answer
    }
}

private final class FakeLock: ScreenLock {
    var locked = false
    func isLocked() -> Bool { locked }
}

private final class FakeLog: ActionLog {
    var lines: [String] = []
    func write(tool: String, target: String?, event: String) throws { lines.append("\(event) \(target ?? "-")") }
}

final class ApprovalTests: XCTestCase {
    private let notes = FakeNotes()
    private let approver = FakeApprover()
    private let lock = FakeLock()
    private let log = FakeLog()
    /// 頼んだ相手が、あと何秒待つか
    private var left = Double.infinity

    private func create(_ text: String, folder: String? = nil, confirm: Tool.Confirm = .beforeRun) -> Reply {
        var args = ["text": text]
        args["folder"] = folder
        return ExecuteTool(
            catalog: [Tool(name: "note_create", risk: .low, confirm: confirm)],
            operations: [NoteCreate(notes: notes)],
            stop: FakeStop(), integrity: FakeIntegrity(), lock: lock, approver: approver, log: log
        ).execute("note_create", args, from: .claudeApp, secondsLeft: { self.left })
    }

    func test全文を見せてOKなら書き本文は記録しない() {
        XCTAssertTrue(create("買い物").ok)
        XCTAssertEqual(approver.asked.map(\.body), ["買い物"])
        XCTAssertEqual(notes.created, ["買い物"])
        XCTAssertEqual(log.lines, ["start 3文字", "done 3文字"])
    }

    func test選んだフォルダに書き確認にも出す() {
        XCTAssertTrue(create("議事録", folder: "仕事").ok)
        XCTAssertEqual(notes.folders, ["仕事"])
        XCTAssertTrue(approver.asked[0].title.contains("「仕事」"))
    }

    func testフォルダがなければ別の場所には書かない() {
        notes.missingFolders = ["仕事"]
        XCTAssertFalse(create("議事録", folder: "仕事").ok)
        XCTAssertEqual(notes.created, [])
    }

    func test標準のメモフォルダが見つからなければ既定の場所に書く() {
        notes.missingFolders = ["メモ"]
        XCTAssertTrue(create("買い物", folder: "メモ").ok)
        XCTAssertEqual(notes.folders, ["メモ", nil])
    }

    func testパスワードのフォルダは聞かずに断る() {
        XCTAssertFalse(create("abc", folder: "パスワード").ok)
        XCTAssertEqual(approver.asked, [])
    }

    func testOKがなければ書かない() {
        approver.answer = false
        XCTAssertFalse(create("買い物").ok)
        XCTAssertEqual(notes.created, [])
        XCTAssertEqual(log.lines, ["refused 3文字"])
    }

    func test相手が待つのをやめた頼みは聞きも書きもしない() {
        left = 0
        for confirm in [Tool.Confirm.beforeRun, .notNeeded] { XCTAssertFalse(create("買い物", confirm: confirm).ok) }
        XCTAssertEqual(approver.asked, [])
        XCTAssertEqual(notes.created, [])
        XCTAssertEqual(log.lines, ["refused 3文字", "refused 3文字"])
    }

    func test答える時間が残っていなければ聞かない() {
        left = 10
        XCTAssertFalse(create("買い物").ok)
        XCTAssertEqual(approver.asked, [])
    }

    func testOKを待つ間に相手が諦めたら書かない() {
        approver.whileAsking = { self.left = 0 }
        XCTAssertFalse(create("買い物").ok)
        XCTAssertEqual(approver.asked.count, 1)
        XCTAssertEqual(notes.created, [])
    }

    func test2回頼まれたら2回聞く() {
        _ = create("買い物")
        _ = create("買い物")
        XCTAssertEqual(approver.asked.count, 2)
    }

    func test空や長すぎる文章は聞かずに断る() {
        XCTAssertFalse(create(" \n").ok)
        XCTAssertFalse(create(String(repeating: "あ", count: 5001)).ok)
        XCTAssertEqual(approver.asked, [])
    }

    func test確認の間にロックされたら書かない() {
        approver.whileAsking = { [lock] in lock.locked = true }
        XCTAssertFalse(create("買い物").ok)
        XCTAssertEqual(notes.created, [])
    }

    func testまだ作っていない種類の確認は断る() {
        for confirm in [Tool.Confirm.approvedByUser, .runByUser] {
            XCTAssertFalse(create("買い物", confirm: confirm).ok)
        }
        XCTAssertEqual(notes.created, [])
    }

    private func delete() -> Reply {
        ExecuteTool(
            catalog: [Tool(name: "note_delete", risk: .medium, confirm: .everyTime)],
            operations: [NoteDelete(notes: notes)],
            stop: FakeStop(), integrity: FakeIntegrity(), lock: lock, approver: approver, log: log
        ).execute("note_delete", ["note": "テストメモ"], from: .claudeApp)
    }

    func test消す前に中身を見せOKの時だけ消す() {
        notes.lookup = sampleNote(text: "大事な中身")
        approver.answer = false
        XCTAssertFalse(delete().ok)
        XCTAssertEqual(notes.changes, [])
        XCTAssertEqual(approver.asked.map(\.body), ["大事な中身"])

        approver.answer = true
        XCTAssertTrue(delete().ok)
        XCTAssertEqual(notes.changes, ["delete x"])
    }

    func test確認の間にメモが変わったら消さない() {
        notes.lookup = sampleNote()
        approver.whileAsking = { [notes] in notes.lookup = sampleNote(text: "書き足された") }
        XCTAssertFalse(delete().ok)
        XCTAssertEqual(notes.changes, [])
    }
}
