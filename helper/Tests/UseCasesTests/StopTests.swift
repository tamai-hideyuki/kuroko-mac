import Domain
import Ports
import UseCases
import XCTest

private struct FakeLock: ScreenLock {
    var locked = false
    func isLocked() -> Bool { locked }
}

private struct AnswerOK: Approver {
    let before: () -> Void
    func ask(_ question: Question, secondsLeft: @escaping () -> Double) -> Bool {
        before()
        return true
    }
}

private final class MemoryLog: ActionLog {
    struct Broken: Error {}
    var events: [String] = []
    var broken = false
    func write(tool: String, target: String?, event: String) throws {
        if broken { throw Broken() }
        events.append(event)
    }
}

final class StopTests: XCTestCase {
    private let stop = FakeStop()
    private let tabs = FakeTabs()
    private let log = MemoryLog()

    override func setUp() { tabs.now = [Tab(browser: "Chrome", window: "1", index: 1, title: "a", url: "https://example.com/")] }

    private func close(changed: [String] = [], whileAsking: @escaping () -> Void = {}) -> Reply {
        ExecuteTool(
            catalog: [Tool(name: "tab_close", risk: .medium, confirm: .everyTime)],
            operations: [CloseTab(tabs: tabs)], stop: stop, integrity: FakeIntegrity(changed: changed), lock: FakeLock(), approver: AnswerOK(before: whileAsking), log: log
        ).execute("tab_close", [:], from: .claudeApp)
    }

    func test停止中は聞きもせず断り記録する() {
        stop.stopped = true
        XCTAssertFalse(close(whileAsking: { XCTFail("確認を出した") }).ok)
        XCTAssertEqual(tabs.closed, [])
        XCTAssertEqual(log.events, ["refused"])
    }

    func test確認の間に止めたらOKでも実行しない() {
        XCTAssertFalse(close(whileAsking: { [stop] in stop.stopped = true }).ok)
        XCTAssertEqual(tabs.closed, [])
        XCTAssertEqual(log.events, ["refused"])
    }

    private func stopAll(from caller: Caller = .claudeApp) -> Reply {
        ExecuteTool(
            catalog: [Tool(name: "stop_all", risk: .low, confirm: .notNeeded)],
            operations: [StopAll(stop: stop)], stop: stop, integrity: FakeIntegrity(changed: ["Node.js"]), lock: FakeLock(locked: true),
            approver: AnswerOK(before: { XCTFail("確認を出した") }), log: log
        ).execute("stop_all", [:], from: caller)
    }

    func test部品が変わっていたら聞きもせず断り記録する() {
        XCTAssertFalse(close(changed: ["server/server.ts"], whileAsking: { XCTFail("確認を出した") }).ok)
        XCTAssertEqual(tabs.closed, [])
        XCTAssertEqual(log.events, ["refused"])
    }

    func test声の停止はロック中でも部品が変わっていても記録を書けなくても効く() {
        log.broken = true
        XCTAssertTrue(stopAll().ok)
        XCTAssertTrue(stop.stopped)
        log.broken = false
        XCTAssertFalse(close().ok)
        XCTAssertEqual(tabs.closed, [])
    }

    func test声の停止もClaudeアプリ以外からは受けない() {
        XCTAssertFalse(stopAll(from: .other("/bin/zsh")).ok)
        XCTAssertFalse(stop.stopped)
    }

    func test止めていなければ実行する() {
        XCTAssertTrue(close().ok)
        XCTAssertEqual(tabs.closed.count, 1)
    }
}
