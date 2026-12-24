import Adapters
import XCTest

final class StopFileTests: XCTestCase {
    func test開き直しても止まったままで解除すれば動く() {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }

        let stop = StopFile(file: file)
        XCTAssertFalse(stop.isStopped())
        stop.stop()
        XCTAssertTrue(StopFile(file: file).isStopped())
        stop.release()
        XCTAssertFalse(stop.isStopped())
        XCTAssertFalse(StopFile(file: file).isStopped())
    }
}
