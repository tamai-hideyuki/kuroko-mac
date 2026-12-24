import Domain
import Ports
import UseCases
import XCTest

final class FocusTabTests: XCTestCase {
    private let tabs = FakeTabs()
    private let kuroko = Tab(browser: "Chrome", window: "1", index: 1, title: "kuroko", url: "https://github.com/a?token=secret")
    private let issues = Tab(browser: "Chrome", window: "1", index: 2, title: "Issues", url: "https://github.com/b")
    private let news = Tab(browser: "Safari", window: "9", index: 1, title: "ニュース", url: "https://example.com/")

    override func setUp() { tabs.all = [kuroko, issues, news] }

    private func run(_ args: [String: String]) -> Reply { FocusTab(tabs: tabs).run(args) }

    func test1つに決まれば題名でもサイト名でも前に出す() {
        XCTAssertTrue(run(["word": "KUROKO"]).ok)
        XCTAssertTrue(run(["word": "Example"]).ok)
        XCTAssertEqual(tabs.focused, [kuroko, news])
    }

    func test2つ以上あれば切り替えず一覧を返し番号で選べる() {
        let reply = run(["word": "GitHub"])
        XCTAssertEqual(reply.data?["tabs"], "1. kuroko（github.com、Chrome）\n2. Issues（github.com、Chrome）")
        XCTAssertEqual(tabs.focused, [])
        XCTAssertTrue(run(["word": "GitHub", "number": "2"]).ok)
        XCTAssertEqual(tabs.focused, [issues])
    }

    func testURLの細かい所では探さず返しもしない() {
        XCTAssertFalse(run(["word": "secret"]).ok)
        XCTAssertFalse(run(["word": "GitHub"]).data?.values.contains { $0.contains("secret") } ?? true)
    }

    func testない言葉おかしな番号動いたタブは切り替えない() {
        XCTAssertFalse(run(["word": "ない"]).ok)
        XCTAssertFalse(run(["word": " "]).ok)
        for number in ["0", "3", "x"] { XCTAssertFalse(run(["word": "GitHub", "number": number]).ok) }
        XCTAssertEqual(tabs.focused, [])
        tabs.result = .changed
        XCTAssertFalse(run(["word": "kuroko"]).ok)
    }
}
