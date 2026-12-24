import Domain
import Ports
import UseCases
import XCTest

private struct FakeMeter: SpeedMeter {
    let result: SpeedResult
    func measure(shouldStop: () -> Bool) -> SpeedResult { shouldStop() ? .stopped : result }
}

final class NetworkSpeedTests: XCTestCase {
    private let stop = FakeStop()

    private func run(_ result: SpeedResult) -> Reply { NetworkSpeed(meter: FakeMeter(result: result), stop: stop).run([:]) }

    func test下りと上りを返す() {
        XCTAssertEqual(run(.measured(down: "100 Mbps", up: "50 Mbps")), .done(["down": "100 Mbps", "up": "50 Mbps"]))
    }

    func test止めた時や測れない時は数字を返さない() {
        XCTAssertFalse(run(.timedOut).ok)
        XCTAssertFalse(run(.failed).ok)
        stop.stopped = true
        XCTAssertFalse(run(.measured(down: "100 Mbps", up: "50 Mbps")).ok)
    }
}
