import Adapters
import XCTest

final class FileActionLogTests: XCTestCase {
    func test書いた記録を読め壊れた行は飛ばす() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let log = FileActionLog(file: file)
        XCTAssertNil(log.entries())

        try Data("こわれた行\n".utf8).write(to: file)
        try log.write(tool: "app_open", target: "メモ", event: "start")
        try log.write(tool: "kill_switch", target: nil, event: "stopped")
        let entries = try XCTUnwrap(log.entries())
        XCTAssertEqual(entries.map(\.tool), ["app_open", "kill_switch"])
        XCTAssertEqual(entries.map(\.target), ["メモ", nil])
    }
}
