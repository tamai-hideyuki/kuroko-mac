import Adapters
import Ports
import XCTest

final class NetworkQualityTests: XCTestCase {
    func test単位つきの速さを読む() {
        let new = "==== SUMMARY ====\nUplink capacity: 71.466 Mbps\nDownlink capacity: 1.159 Gbps\nResponsiveness: Medium (348 RPM)\n"
        XCTAssertEqual(NetworkQualityCommand.parse(new), .measured(down: "1.159 Gbps", up: "71.466 Mbps"))
        let old = "Upload capacity: 71.466 Mbps\nDownload capacity: 115.972 Mbps\n"
        XCTAssertEqual(NetworkQualityCommand.parse(old), .measured(down: "115.972 Mbps", up: "71.466 Mbps"))
    }

    func test形が違えば数字を作らない() {
        XCTAssertEqual(NetworkQualityCommand.parse("Downlink capacity: 115 Mbps"), .failed)
        XCTAssertEqual(NetworkQualityCommand.parse(""), .failed)
    }
}
