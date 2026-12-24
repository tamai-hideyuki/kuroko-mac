import Domain
import Ports
import UseCases
import XCTest

private final class FakeWeb: WebOpener, KnownHosts {
    var opened: [String] = []
    var hosts: Set<String> = ["github.com"]
    var used: [String?] = []
    func open(_ address: WebAddress, with browser: InstalledApp?) -> Bool {
        opened.append(address.text)
        used.append(browser?.path)
        return true
    }
    func browsers() -> [InstalledApp] {
        ["Safari", "Google Chrome", "Firefox", "Firefox Nightly"].map { InstalledApp(names: [$0], path: $0) }
    }
    func contains(_ host: String) -> Bool { hosts.contains(host) }
    func add(_ host: String) { hosts.insert(host) }
}

private struct Unlocked: ScreenLock {
    func isLocked() -> Bool { false }
}

private struct NoLog: ActionLog {
    func write(tool: String, target: String?, event: String) throws {}
}

private final class CountingApprover: Approver {
    var answer = true
    var bodies: [String] = []
    func ask(_ question: Question, secondsLeft: @escaping () -> Double) -> Bool {
        bodies.append(question.body)
        return answer
    }
}

final class BrowserTests: XCTestCase {
    private let web = FakeWeb()
    private let approver = CountingApprover()

    private func execute(_ tool: String, _ args: [String: String]) -> Reply {
        ExecuteTool(
            catalog: [
                Tool(name: "browser_open_url", risk: .low, confirm: .conditional),
                Tool(name: "browser_search", risk: .low, confirm: .conditional),
            ],
            operations: [BrowserOpenURL(opener: web, known: web), BrowserSearch(opener: web)],
            stop: FakeStop(), integrity: FakeIntegrity(), lock: Unlocked(), approver: approver, log: NoLog()
        ).execute(tool, args, from: .claudeApp)
    }

    private func open(_ url: String) -> Bool { execute("browser_open_url", ["url": url]).ok }

    func test知っているサイトの短いURLは聞かずに開く() {
        XCTAssertTrue(open("https://github.com/tamai-hideyuki/kuroko"))
        XCTAssertEqual(approver.bodies, [])
    }

    func test初めてのサイトは全文を見せて次から聞かない() {
        XCTAssertTrue(open("https://example.com/a"))
        XCTAssertTrue(open("https://example.com/b"))
        XCTAssertEqual(approver.bodies, ["https://example.com/a"])
    }

    func test断ったサイトは開かず覚えない() {
        approver.answer = false
        XCTAssertFalse(open("https://example.com/a"))
        XCTAssertEqual(web.opened, [])
        XCTAssertEqual(web.hosts, ["github.com"])
    }

    func test情報を付けられるURLは知っているサイトでも聞く() {
        let long = "https://github.com/" + String(repeating: "a", count: 200)
        for url in ["https://github.com/?q=secret", "https://github.com/#secret", long] { XCTAssertTrue(open(url)) }
        XCTAssertEqual(approver.bodies.count, 3)
    }

    func testWeb以外や名前を埋め込んだURLは聞かずに断る() {
        for url in ["file:///etc/passwd", "slack://channel", "javascript:alert(1)", "https://user:pass@github.com/", "github.com", ""] {
            XCTAssertFalse(open(url), url)
        }
        XCTAssertEqual(approver.bodies, [])
        XCTAssertEqual(web.opened, [])
    }

    func testブラウザを選べる一部の名前は1つに決まる時だけ() {
        func search(_ browser: String) -> Bool { execute("browser_search", ["words": "a", "browser": browser]).ok }
        XCTAssertTrue(search("safari"))
        XCTAssertTrue(search("Chrome"))
        XCTAssertTrue(search("Firefox"))
        XCTAssertFalse(search("fire"))
        XCTAssertFalse(search("Slack"))
        XCTAssertFalse(search(""))
        XCTAssertEqual(web.used, ["Safari", "Google Chrome", "Firefox"])
    }

    func test短い言葉は聞かずに検索する() {
        XCTAssertTrue(execute("browser_search", ["words": "C++ & Swift"]).ok)
        XCTAssertEqual(approver.bodies, [])
        XCTAssertEqual(web.opened, ["https://www.google.com/search?q=C%2B%2B%20%26%20Swift"])
    }

    func test長い言葉やキーらしい文字は聞く() {
        approver.answer = false
        XCTAssertFalse(execute("browser_search", ["words": String(repeating: "あ", count: 101)]).ok)
        XCTAssertFalse(execute("browser_search", ["words": "これ sk-abcdefghijklmnop1234 は何"]).ok)
        XCTAssertEqual(approver.bodies.count, 2)
        XCTAssertEqual(web.opened, [])
    }
}
