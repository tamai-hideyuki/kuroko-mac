import Domain
import Ports
import UseCases
import XCTest

private final class FakeSwitcher: SpaceSwitcher {
    var allowed = true
    var separate = true
    var connected: [Screen] = []
    var moved: [Direction] = []
    var movedScreens: [Screen?] = []
    func isAllowed() -> Bool { allowed }
    func movesScreensSeparately() -> Bool { separate }
    func screens() -> [Screen] { connected }
    func move(_ direction: Direction, on screen: Screen?) {
        moved.append(direction)
        movedScreens.append(screen)
    }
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

    private let builtin = Screen(x: 0, y: 0, width: 1470, height: 956, isBuiltIn: true)
    private let external = Screen(x: 1470, y: -100, width: 1920, height: 1080, isBuiltIn: false)

    func test画面を言わなければカーソルのある画面に任せる() {
        switcher.connected = [builtin, external]
        XCTAssertTrue(run(["direction": "left"]).ok)
        XCTAssertEqual(switcher.movedScreens, [nil])
    }

    func test内蔵ともう一つの画面を選べる() {
        switcher.connected = [builtin, external]
        XCTAssertTrue(run(["direction": "right", "screen": "builtin"]).ok)
        XCTAssertTrue(run(["direction": "left", "screen": "external"]).ok)
        XCTAssertEqual(switcher.moved, [.right, .left])
        XCTAssertEqual(switcher.movedScreens, [builtin, external])
    }

    func test1枚に決まらなければ動かさない() {
        switcher.connected = [builtin]
        XCTAssertFalse(run(["direction": "right", "screen": "external"]).ok)
        switcher.connected = [builtin, external, external]
        XCTAssertFalse(run(["direction": "right", "screen": "external"]).ok)
        XCTAssertFalse(run(["direction": "right", "screen": "左"]).ok)
        XCTAssertEqual(switcher.moved, [])
    }

    func test全画面が一緒に動く設定なら画面を選ばせない() {
        switcher.connected = [builtin, external]
        switcher.separate = false
        XCTAssertFalse(run(["direction": "right", "screen": "builtin"]).ok)
        XCTAssertTrue(run(["direction": "right"]).ok)
        XCTAssertEqual(switcher.movedScreens, [nil])
    }
}
