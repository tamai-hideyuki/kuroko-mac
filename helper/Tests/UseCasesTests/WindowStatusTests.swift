import Domain
import XCTest

final class WindowStatusTests: XCTestCase {
    private func sight(_ change: (inout Sight) -> Void = { _ in }) -> WindowStatus {
        var sight = Sight(
            claudeApp: true, server: true, helper: true, stopped: false, changed: false,
            last: LogEntry(time: "12/24 12:10", tool: "tab_focus", target: "ひみつの題名", event: "done"), lastIsCurrent: true,
            sinceLast: 60)
        change(&sight)
        return WindowStatus(sight)
    }

    func test全部動いていれば待機と前回の結果を出す() {
        let status = sight()
        XCTAssertEqual([status.claude, status.server, status.kuroko], [.good, .good, .good])
        XCTAssertEqual(status.title, "控えています")
        XCTAssertEqual(status.next, "前回 12/24 12:10 タブを出す：終わった")
    }

    func test相手の名前は出さない() {
        for event in ["start", "done", "refused"] {
            let status = sight { $0.last = LogEntry(time: "", tool: "note_read", target: "ひみつの題名", event: event) }
            XCTAssertFalse((status.title + status.now + status.next).contains("ひみつ"))
        }
    }

    func test始めた記録が最後なら動作中() {
        let start = LogEntry(time: "", tool: "note_create", target: nil, event: "start")
        XCTAssertEqual(sight { $0.last = start }.now, "作業中：メモを作る")
        // ヘルパーが途中で落ちて開き直した時は、前の「始めた」を動作中とみなさない
        XCTAssertEqual(sight { $0.last = start; $0.lastIsCurrent = false }.title, "控えています")
    }

    func test終わった直後だけ終わりの場面にする() {
        XCTAssertEqual(sight { $0.sinceLast = 1 }.scene, .done)
        XCTAssertEqual(sight { $0.sinceLast = 5 }.scene, .wait)
        XCTAssertEqual(sight { $0.sinceLast = 1; $0.lastIsCurrent = false }.scene, .wait)
    }

    func test困った状態はランプと言葉に出す() {
        XCTAssertEqual(sight { $0.helper = false }.kuroko, .bad)
        XCTAssertEqual(sight { $0.stopped = true }.kuroko, .rest)
        XCTAssertEqual(sight { $0.changed = true }.title, "確かめてください")
        XCTAssertEqual(sight { $0.server = false }.server, .bad)
        XCTAssertEqual(sight { $0.claudeApp = false; $0.server = false }.now, "Claudeアプリが閉じています")
    }

    func testどの道具にも小窓での呼び方がある() {
        XCTAssertEqual(WindowStatus.unnamed(in: toolCatalog), [])
    }
}
