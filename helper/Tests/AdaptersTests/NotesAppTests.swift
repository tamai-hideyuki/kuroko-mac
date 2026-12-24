import Adapters
import XCTest

final class NotesAppTests: XCTestCase {
    func test引用符と円記号を閉じ込める() {
        XCTAssertEqual(AppleScript.literal(#"a"b\c"#), #""a\"b\\c""#)
    }

    func testフォルダ名も閉じ込める() {
        let script = NotesApp.script("本文", in: #"仕事" & "x"#)
        XCTAssertTrue(script.contains(#"whose name is "仕事\" & \"x""#))
    }

    func test本文を探す時は言葉を閉じ込めパスワードのフォルダを除く() {
        let script = NotesApp.bodyScript(#"a" & "b"#)
        XCTAssertTrue(script.contains(#"plaintext contains "a\" & \"b""#))
        XCTAssertTrue(script.contains(#"{"パスワード", "最近削除した項目", "Recently Deleted"} does not contain boxName"#))
    }

    func test記号と改行をHTMLにする() {
        XCTAssertEqual(NotesApp.html("題<b>\n\n本文&"), "<div>題&lt;b&gt;</div><div><br></div><div>本文&amp;</div>")
    }

    func test1か所だけの言葉を直す() {
        XCTAssertEqual(NotesApp.replaceOnce("牛乳", with: "豆乳", in: "<div>牛乳</div>"), "<div>豆乳</div>")
        XCTAssertNil(NotesApp.replaceOnce("牛乳", with: "豆乳", in: "<div>牛乳と牛乳</div>"))
        XCTAssertNil(NotesApp.replaceOnce("牛乳", with: "豆乳", in: "<div>卵</div>"))
    }

    func testタグや記号の途中は直さない() {
        XCTAssertNil(NotesApp.replaceOnce("div", with: "x", in: "<div>a</div>"))
        XCTAssertNil(NotesApp.replaceOnce("amp", with: "x", in: "<div>a&amp;b</div>"))
        XCTAssertEqual(NotesApp.replaceOnce("a&amp;b", with: "c", in: "<div>a&amp;b</div>"), "<div>c</div>")
    }
}
