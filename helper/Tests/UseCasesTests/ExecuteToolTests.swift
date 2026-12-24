import Domain
import Ports
import UseCases
import XCTest

private struct FakeFrontmost: FrontmostApp {
    var app: App?
    func current() -> App? { app }
}

private struct FakeLock: ScreenLock {
    var locked = false
    func isLocked() -> Bool { locked }
}

private struct NoApprover: Approver {
    func ask(_ question: Question, secondsLeft: @escaping () -> Double) -> Bool { false }
}

private final class FakeLog: ActionLog {
    struct Broken: Error {}
    var events: [String] = []
    var broken = false
    func write(tool: String, target: String?, event: String) throws {
        if broken { throw Broken() }
        events.append(event)
    }
}

final class ExecuteToolTests: XCTestCase {
    private let slack = App(name: "Slack", bundleID: "com.example.slack")
    private let secret = App(name: "Secret", bundleID: "com.example.secret")
    private let log = FakeLog()

    private func execute(
        _ name: String = "frontmost_get", app: App?, locked: Bool = false, confirm: Tool.Confirm = .notNeeded,
        from caller: Caller = .claudeApp
    ) -> Reply {
        ExecuteTool(
            catalog: [Tool(name: "frontmost_get", risk: .low, confirm: confirm)],
            operations: [
                FrontmostGet(frontmost: FakeFrontmost(app: app), denylist: ReadDenylist(bundleIDs: [secret.bundleID]))
            ],
            stop: FakeStop(), integrity: FakeIntegrity(), lock: FakeLock(locked: locked),
            approver: NoApprover(),
            log: log
        ).execute(name, [:], from: caller)
    }

    func test前のアプリ名を返し前後を記録する() {
        XCTAssertEqual(execute(app: slack), .done(["app": "Slack"]))
        XCTAssertEqual(log.events, ["start", "done"])
    }

    func test登録されていない道具は断り記録する() {
        XCTAssertFalse(execute("shell_run", app: slack).ok)
        XCTAssertEqual(log.events, ["refused"])
    }

    func testClaudeアプリ以外からの頼みは断り記録する() {
        XCTAssertFalse(execute(app: slack, from: .other("/bin/zsh")).ok)
        XCTAssertEqual(log.events, ["refused"])
    }

    func testロック中は断る() {
        XCTAssertFalse(execute(app: slack, locked: true).ok)
        XCTAssertEqual(log.events, ["refused"])
    }

    func test確認の文を作れない道具は断る() {
        XCTAssertFalse(execute(app: slack, confirm: .everyTime).ok)
        XCTAssertEqual(log.events, ["refused"])
    }

    func test記録できなければ実行しない() {
        log.broken = true
        XCTAssertFalse(execute(app: slack).ok)
    }

    func test読み取り禁止のアプリは名前を返さない() {
        let reply = execute(app: secret)
        XCTAssertFalse(reply.ok)
        XCTAssertFalse(reply.message?.contains("Secret") ?? true)
    }

    func testアプリが分からなければ断る() {
        XCTAssertFalse(execute(app: nil).ok)
        XCTAssertEqual(log.events, ["start", "failed"])
    }
}
