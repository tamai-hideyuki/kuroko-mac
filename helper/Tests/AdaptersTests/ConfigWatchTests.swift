import Adapters
import XCTest

final class ConfigWatchTests: XCTestCase {
    private let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    override func setUpWithError() throws {
        try write("node", "node")
        try write("repo/server/server.ts", "server")
        try write("repo/catalog/tools.yaml", "tools")
        try write("repo/node_modules/a/index.js", "a")
        try register(args: "server.ts")
    }

    override func tearDown() { try? FileManager.default.removeItem(at: root) }

    private func write(_ path: String, _ text: String) throws {
        let file = root.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file)
    }

    private func register(args: String, theme: String = "dark") throws {
        let config: [String: Any] = [
            "theme": theme,
            "mcpServers": ["kuroko": ["command": "\(root.path)/node", "args": ["\(root.path)/repo/server/\(args)"]]],
        ]
        try JSONSerialization.data(withJSONObject: config).write(to: root.appendingPathComponent("claude.json"))
    }

    private func makeWatch() -> ConfigWatch {
        ConfigWatch(
            claudeConfig: root.appendingPathComponent("claude.json"),
            knownHosts: root.appendingPathComponent("known-hosts.txt"),
            baseline: root.appendingPathComponent("baseline.json"))
    }

    func test確かめるまでは変わった扱いで確かめたら開き直しても変わっていない() {
        let first = makeWatch()
        XCTAssertFalse(first.changes().isEmpty)
        first.accept(first.snapshot())
        XCTAssertEqual(first.changes(), [])
        XCTAssertEqual(makeWatch().changes(), [])
    }

    func test部品や登録が変わったら名前で分かる() throws {
        let watch = makeWatch()
        watch.accept(watch.snapshot())
        try write("repo/catalog/tools.yaml", "changed")
        try write("repo/server/new.ts", "new")
        try write("repo/node_modules/a/index.js", "changed")
        try write("node", "changed")
        XCTAssertEqual(watch.changes(), ["Node.js", "catalog/tools.yaml", "node_modules", "server/new.ts"])

        watch.accept(watch.snapshot())
        try register(args: "other.ts")
        XCTAssertEqual(watch.changes(), ["Claudeアプリへの登録"])
    }

    func testClaudeアプリの関係ない設定とテストの変更は気にしない() throws {
        let watch = makeWatch()
        watch.accept(watch.snapshot())
        try register(args: "server.ts", theme: "light")
        try write("repo/server/server.test.ts", "test")
        XCTAssertEqual(watch.changes(), [])
    }

    func test見せた後に変わったものは認めない() throws {
        let watch = makeWatch()
        let shown = watch.snapshot()
        try write("repo/server/server.ts", "changed")
        watch.accept(shown)
        XCTAssertEqual(watch.changes(), ["server/server.ts"])
    }

    func test覚えたサイトは自分で足した時だけ認める() throws {
        let watch = makeWatch()
        watch.accept(watch.snapshot())
        try write("known-hosts.txt", "example.com")
        XCTAssertEqual(watch.changes(), ["known-hosts.txt"])
        watch.acceptKnownHosts()
        XCTAssertEqual(watch.changes(), [])
    }
}
