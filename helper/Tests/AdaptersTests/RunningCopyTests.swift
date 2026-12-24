import Adapters
import XCTest

final class RunningCopyTests: XCTestCase {
    private func copy(_ pid: pid_t, _ seconds: Double?) -> RunningCopy.Copy {
        RunningCopy.Copy(pid: pid, launchedAt: seconds.map { Date(timeIntervalSince1970: $0) })
    }

    func test先に動いているものがあれば後の方だけが終わる() {
        XCTAssertFalse(RunningCopy.isLater(copy(5, 10), than: []))
        // 番号は一周して小さくなることがあるので、時刻を優先する
        XCTAssertTrue(RunningCopy.isLater(copy(5, 20), than: [copy(9, 10)]))
        XCTAssertFalse(RunningCopy.isLater(copy(9, 10), than: [copy(5, 20)]))
    }

    func test同時に開いても必ず1つは残る() {
        for time in [10, nil] as [Double?] {
            XCTAssertFalse(RunningCopy.isLater(copy(5, time), than: [copy(9, time)]))
            XCTAssertTrue(RunningCopy.isLater(copy(9, time), than: [copy(5, time)]))
        }
    }
}
