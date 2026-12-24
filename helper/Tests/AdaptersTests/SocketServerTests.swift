@testable import Adapters
import Domain
import XCTest

final class SocketServerTests: XCTestCase {
    private var left: [String: Double] = [:]

    /// 頼みを処理するたびに、残りの秒数を控える。「slow」だけは、しばらくかかる
    private func start(patience: TimeInterval, finished: XCTestExpectation) throws -> String {
        let path = NSTemporaryDirectory() + "s\(UInt32.random(in: 0...UInt32.max)).sock"
        let server = SocketServer(path: path, patience: patience, identify: { _ in .claudeApp }) { tool, _, _, secondsLeft in
            if tool == "slow" { usleep(500_000) }
            self.left[tool] = secondsLeft()
            if tool == "last" { finished.fulfill() }
            return .done("")
        }
        try server.start()
        return path
    }

    private func ask(_ tool: String, at path: String) throws -> Int32 {
        let socket = try XCTUnwrap(UnixSocket.connect(to: path))
        XCTAssertTrue(UnixSocket.send(["tool": tool], to: socket))
        return socket
    }

    func test順番待ちの間も残りの秒数が減る() throws {
        let finished = expectation(description: "")
        let path = try start(patience: 0.3, finished: finished)
        let sockets = [try ask("slow", at: path), try ask("last", at: path)]
        wait(for: [finished], timeout: 5)
        XCTAssertLessThanOrEqual(try XCTUnwrap(left["last"]), 0)
        sockets.forEach { close($0) }
    }

    func test順番待ちの間に切った相手は残り0になる() throws {
        let finished = expectation(description: "")
        let path = try start(patience: 60, finished: finished)
        let slow = try ask("slow", at: path)
        close(try ask("gone", at: path))
        let last = try ask("last", at: path)
        wait(for: [finished], timeout: 5)
        // 切れた相手は、中身を見る前に断られることもある
        XCTAssertLessThanOrEqual(left["gone"] ?? 0, 0)
        XCTAssertGreaterThan(try XCTUnwrap(left["last"]), 0)
        close(slow)
        close(last)
    }
}
