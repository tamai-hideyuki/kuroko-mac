import Domain
import Ports
import UseCases
import XCTest

private struct FakeReader: ActionLogReader {
    var all: [LogEntry]?
    func entries() -> [LogEntry]? { all }
}

final class ActionLogReadTests: XCTestCase {
    private func entry(_ time: String, _ tool: String, _ event: String, _ target: String? = nil) -> LogEntry {
        LogEntry(time: time, tool: tool, target: target, event: event)
    }

    private func run(_ entries: [LogEntry]?, _ args: [String: String] = [:]) -> Reply {
        ActionLogRead(reader: FakeReader(all: entries)).run(args)
    }

    func test始めと終わりを1件にまとめ新しい順に返す() {
        let reply = run([
            entry("12/23 13:00", "app_open", "start", "メモ"), entry("12/23 13:00", "app_open", "done", "メモ"),
            entry("12/23 13:20", "network_speed", "start"), entry("12/23 13:21", "kill_switch", "stopped"),
            entry("12/23 13:30", "tab_close", "refused", "GitHub"), entry("12/23 13:31", "action_log_read", "start"),
        ])
        XCTAssertEqual(reply.data?["actions"], """
        12/23 13:30 tab_close（GitHub）：断った
        12/23 13:21 kill_switch：全部止めた
        12/23 13:20 network_speed：始めたが、終わった記録がない
        12/23 13:00 app_open（メモ）：終わった
        """)
    }

    func test件数と道具で絞れる() {
        let entries = (0..<8).map { entry("12/23 13:0\($0)", $0 % 2 == 0 ? "tab_focus" : "app_open", "refused") }
        XCTAssertEqual(run(entries).data?["count"], "5")
        XCTAssertEqual(run(entries, ["tool": "tab_focus", "count": "1"]).data?["actions"], "12/23 13:06 tab_focus：断った")
        for count in ["0", "21", "x"] { XCTAssertFalse(run(entries, ["count": count]).ok) }
    }

    func test読めない時と記録がない時を区別する() {
        XCTAssertFalse(run(nil).ok)
        XCTAssertTrue(run([]).ok)
    }
}
