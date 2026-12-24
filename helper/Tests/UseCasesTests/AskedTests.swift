import Domain
import XCTest

final class AskedTests: XCTestCase {
    private func asked(_ title: String) -> Asked { Asked(id: "1", title: title, body: "中身", note: "", seconds: 90) }

    func test短い見出しはそのまま() {
        let short = asked("「メモ」の「買い物」を消すね。本当に消していい？")
        XCTAssertEqual(short.headline, short.title)
        XCTAssertEqual(short.fullText, "中身")
    }

    func test長い見出しでも何をするかは残り全文は中身に出る() {
        let name = String(repeating: "長い題名", count: 50)
        for end in ["を消すね。本当に消していい？", "を、Claudeに読ませるね。合ってる？"] {
            let long = asked("「メモ」の「\(name)」\(end)")
            XCTAssertTrue(long.headline.hasPrefix("「メモ」の「"))
            XCTAssertTrue(long.headline.hasSuffix(end))
            XCTAssertLessThan(long.headline.count, 60)
            XCTAssertEqual(long.fullText, "\(long.title)\n\n中身")
        }
    }

    func test見出しの改行は1行にまとめる() {
        XCTAssertEqual(asked("1行目\n消すね").headline, "1行目 消すね")
    }
}
