import Domain
import Ports
import UseCases
import XCTest

private final class FakeSwitcher: SpaceSwitcher {
    var allowed = true
    var moved: [Direction] = []
    func isAllowed() -> Bool { allowed }
    func move(_ direction: Direction) { moved.append(direction) }
}

final class SpaceSwitchTests: XCTestCase {
    private let switcher = FakeSwitcher()

    private func run(_ args: [String: String]) -> Reply { SpaceSwitch(switcher: switcher).run(args) }

    func test指定した向きに1回だけ動かす() {
        XCTAssertTrue(run(["direction": "right"]).ok)
        XCTAssertEqual(switcher.moved, [.right])
    }

    func test向きがおかしければ動かさない() {
        XCTAssertFalse(run(["direction": "up"]).ok)
        XCTAssertFalse(run([:]).ok)
        XCTAssertEqual(switcher.moved, [])
    }

    func test許可がなければ動かさない() {
        switcher.allowed = false
        XCTAssertFalse(run(["direction": "left"]).ok)
        XCTAssertEqual(switcher.moved, [])
    }
}
