import Domain
import Ports
import UseCases
import XCTest

final class RedactorTests: XCTestCase {
    private let mask = Redactor.mask

    func testキーやパスワードらしい文字を伏せる() {
        let cases = [
            "鍵は sk-abcdefghij1234567890 です": "鍵は \(mask) です",
            "ghp_abcdefghij1234567890": mask,
            "API_TOKEN=abc123": "API_TOKEN=\(mask)",
            "パスワード：ひみつ1234\n次の行": "パスワード：\(mask)\n次の行",
            "Authorization: Bearer abcdefgh.ijkl": "Authorization: Bearer \(mask)",
            "https://example.com/a?key=1 を見る": "https://example.com/a?\(mask) を見る",
            "https://me:pass@example.com/": "https://\(mask)@example.com/",
            "abcdefghijkl1234567890ABCDEF": mask,
            "-----BEGIN PRIVATE KEY-----\nabc\n-----END PRIVATE KEY-----\n後ろ": "\(mask)\n後ろ",
        ]
        for (text, expected) in cases { XCTAssertEqual(Redactor.redact(text), expected) }
    }

    func test普通の文章はそのまま() {
        for text in [
            "明日は10時に京都のカフェ", "tamai-hideyuki/kuroko: 声で頼んだ操作だけを動かす", "https://github.com/tamai-hideyuki/kuroko",
            "パスワードを変えた", "TabRulesAndExecuteToolTestsSwift", "2026-12-23 13:05",
        ] { XCTAssertEqual(Redactor.redact(text), text) }
    }

    func test道具の答えと記録は伏せてから出す() {
        let tabs = FakeTabs()
        tabs.all = [Tab(browser: "Chrome", window: "1", index: 1, title: "token=abc123", url: "https://example.com/")]
        let log = TargetLog()
        let reply = ExecuteTool(
            catalog: [Tool(name: "tab_focus", risk: .low, confirm: .notNeeded)],
            operations: [FocusTab(tabs: tabs)], stop: FakeStop(), integrity: FakeIntegrity(), lock: Unlocked(), approver: NoApprover(), log: log
        ).execute("tab_focus", ["word": "token=abc123"], from: .claudeApp)

        XCTAssertEqual(reply.data?["tab"], "token=\(mask)")
        XCTAssertEqual(log.targets, ["token=\(mask)", "token=\(mask)"])
    }
}

private struct Unlocked: ScreenLock {
    func isLocked() -> Bool { false }
}

private struct NoApprover: Approver {
    func ask(_ question: Question, secondsLeft: @escaping () -> Double) -> Bool { false }
}

private final class TargetLog: ActionLog {
    var targets: [String?] = []
    func write(tool: String, target: String?, event: String) throws { targets.append(target) }
}
