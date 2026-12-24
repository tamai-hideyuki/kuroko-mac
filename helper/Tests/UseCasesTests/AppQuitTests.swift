import Domain
import Ports
import UseCases
import XCTest

private final class FakeRunning: RunningApps {
    var apps = [
        RunningApp(names: ["メモ", "Notes"], bundleID: "com.apple.Notes", pid: 1),
        RunningApp(names: ["Google Chrome"], bundleID: "com.google.Chrome", pid: 2),
        RunningApp(names: ["Claude"], bundleID: "com.anthropic.claudefordesktop", pid: 3),
        RunningApp(names: ["Finder"], bundleID: "com.apple.finder", pid: 4),
    ]
    var result = QuitResult.done
    var quitted: [Int32] = []
    func all() -> [RunningApp] { apps }
    func quit(_ app: RunningApp) -> QuitResult {
        quitted.append(app.pid)
        return result
    }
}

final class AppQuitTests: XCTestCase {
    private let running = FakeRunning()

    private func prepare(_ name: String) -> Prepared { AppQuit(running: running).prepare(["app": name]) }

    private func assertRefused(_ name: String, line: UInt = #line) {
        guard case .refused = prepare(name) else { return XCTFail("断っていない", line: line) }
        XCTAssertEqual(running.quitted, [], line: line)
    }

    func test確認してから終了する() {
        guard case .ready(let question?, let action) = prepare("notes") else { return XCTFail("確認がない") }
        XCTAssertTrue(question.title.contains("メモ"))
        XCTAssertEqual(running.quitted, [])
        XCTAssertTrue(action().ok)
        XCTAssertEqual(running.quitted, [1])
    }

    func test名前の一部でも1つに決まれば終了する() {
        guard case .ready(_?, let action) = prepare("chrome") else { return XCTFail("確認がない") }
        XCTAssertTrue(action().ok)
        XCTAssertEqual(running.quitted, [2])
    }

    func test会話や操作が切れるアプリ動いていないアプリ決まらない名前は断る() {
        for name in ["Claude", "Finder", "Slack", " "] { assertRefused(name) }
        running.apps.append(RunningApp(names: ["Google Chrome Canary"], bundleID: "com.google.Chrome.canary", pid: 5))
        assertRefused("chrome")
    }

    func testまだ動いていたら終了したと言わない() {
        running.result = .stillRunning
        XCTAssertFalse(AppQuit(running: running).run(["app": "メモ"]).ok)
    }
}
