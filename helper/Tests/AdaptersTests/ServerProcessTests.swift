import Adapters
import XCTest

final class ServerProcessTests: XCTestCase {
    func test引数だけを読み環境変数は読まない() {
        let bytes: [UInt8] = [2, 0, 0, 0] + Array("/bin/node\0\0\0\0node\0/a/server.ts\0TOKEN=x\0".utf8)
        XCTAssertEqual(ServerProcess.arguments(in: bytes), ["node", "/a/server.ts"])
    }

    func test壊れた並びなら空() {
        XCTAssertEqual(ServerProcess.arguments(in: []), [])
        XCTAssertEqual(ServerProcess.arguments(in: [1, 0, 0, 0, 65]), [])
    }
}
