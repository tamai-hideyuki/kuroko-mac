import Domain
import Ports
import UseCases
import XCTest

final class CloseTabTests: XCTestCase {
    private let tabs = FakeTabs()
    private let cafe = Tab(browser: "Chrome", window: "1", index: 3, title: "京都 カフェ", url: "https://www.google.com/search?q=secret")
    private let repo = Tab(browser: "Chrome", window: "1", index: 1, title: "kuroko", url: "https://github.com/a")
    private let issues = Tab(browser: "Chrome", window: "1", index: 2, title: "Issues", url: "https://github.com/b")

    override func setUp() {
        tabs.all = [repo, issues, cafe]
        tabs.now = [cafe]
    }

    private func prepare(_ args: [String: String]) -> Prepared { CloseTab(tabs: tabs).prepare(args) }

    func test言葉がなければ今のタブを見せてOKの後にだけ閉じる() {
        guard case .ready(let question?, let action) = prepare([:]) else { return XCTFail("確認がない") }
        XCTAssertEqual(question.body, "京都 カフェ\nwww.google.com（Chrome）")
        XCTAssertEqual(tabs.closed, [])
        // 確認の間に別のタブへ移っても、見せたタブを閉じる
        tabs.now = [repo]
        XCTAssertTrue(action().ok)
        XCTAssertEqual(tabs.closed, [cafe])
    }

    func test2つ以上あれば確認を出さず一覧を返し番号で選べる() {
        guard case .answer(let reply) = prepare(["word": "GitHub"]) else { return XCTFail("一覧がない") }
        XCTAssertEqual(reply.data?["count"], "2")
        XCTAssertEqual(tabs.closed, [])
        guard case .ready(let question?, _) = prepare(["word": "GitHub", "number": "2"]) else { return XCTFail("確認がない") }
        XCTAssertTrue(question.body.contains("Issues"))
    }

    func test見つからない時や閉じきれない時は成功と言わない() {
        guard case .refused = prepare(["word": "ない"]) else { return XCTFail("断っていない") }
        guard case .refused = prepare(["word": ""]) else { return XCTFail("断っていない") }
        tabs.now = []
        guard case .refused = prepare([:]) else { return XCTFail("断っていない") }
        for result in [TabResult.changed, .stillOpen] {
            tabs.result = result
            XCTAssertFalse(CloseTab(tabs: tabs).run(["word": "kuroko"]).ok)
        }
    }
}
