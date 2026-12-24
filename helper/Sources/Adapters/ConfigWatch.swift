import CryptoKit
import Foundation
import Ports

/// Claudeアプリへの登録・サーバーの部品・Node.js・覚えたサイトの指紋を取り、本人が確かめた時のものと比べる。
/// 控えは普通のファイルなので、控えごと書き換える相手は防げない。うっかりや、ほかのAIの書き換えに気づくためのもの。
public final class ConfigWatch: Integrity {
    /// 名前 → 指紋
    public typealias Snapshot = [String: String]

    /// 変わったか、元に戻ったかした時に呼ぶ
    public var onChange: () -> Void = {}
    public private(set) var isChanged = false

    private let claudeConfig: URL
    private let knownHosts: URL
    private let baseline: URL

    public init(claudeConfig: URL, knownHosts: URL, baseline: URL) {
        self.claudeConfig = claudeConfig
        self.knownHosts = knownHosts
        self.baseline = baseline
    }

    public func changes() -> [String] { changes(in: snapshot()) }

    public func changes(in now: Snapshot) -> [String] {
        let before = saved ?? [:]
        let names = Set(before.keys).union(now.keys).filter { before[$0] != now[$0] }.sorted()
        if isChanged != !names.isEmpty {
            isChanged.toggle()
            onChange()
        }
        return names
    }

    /// 本人に見せた時の指紋を控えにする。見せた後に変わったものは含めない
    public func accept(_ shown: Snapshot) {
        guard let data = try? JSONEncoder().encode(shown),
              (try? data.write(to: baseline, options: .atomic)) != nil
        else { return }
        _ = changes()
    }

    /// kuroko自身が覚えたサイトを足した時だけ、その1つの控えを直す
    public func acceptKnownHosts() {
        guard var before = saved else { return }
        before[knownHosts.lastPathComponent] = Self.fingerprint(of: knownHosts)
        accept(before)
    }

    private var saved: Snapshot? {
        (try? Data(contentsOf: baseline)).flatMap { try? JSONDecoder().decode(Snapshot.self, from: $0) }
    }

    public func snapshot() -> Snapshot {
        var found = [knownHosts.lastPathComponent: Self.fingerprint(of: knownHosts)]
        let entry = registration()
        found["Claudeアプリへの登録"] = entry
            .flatMap { try? JSONSerialization.data(withJSONObject: $0, options: .sortedKeys) }.map(Self.hex) ?? Self.missing
        found["Node.js"] = (entry?["command"] as? String).map { Self.fingerprint(of: URL(fileURLWithPath: $0)) } ?? Self.missing

        guard let server = (entry?["args"] as? [String])?.first else { return found }
        let root = URL(fileURLWithPath: server).deletingLastPathComponent().deletingLastPathComponent()
        for folder in ["server", "catalog"] {
            let files = (try? FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent(folder).path)) ?? []
            for file in files where !file.hasSuffix(".test.ts") && file != ".DS_Store" {
                found["\(folder)/\(file)"] = Self.fingerprint(of: root.appendingPathComponent("\(folder)/\(file)"))
            }
        }
        for name in ["package.json", "package-lock.json", "node_modules"] {
            found[name] = Self.fingerprint(of: root.appendingPathComponent(name))
        }
        return found
    }

    private func registration() -> [String: Any]? {
        guard let data = try? Data(contentsOf: claudeConfig),
              let config = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let servers = config["mcpServers"] as? [String: Any]
        else { return nil }
        return servers["kuroko"] as? [String: Any]
    }

    private static let missing = "なし"

    /// フォルダなら、中の全ファイルの場所と中身をまとめて1つの指紋にする
    private static func fingerprint(of url: URL) -> String {
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder) else { return missing }
        guard isFolder.boolValue else { return content(of: url) }

        var all = SHA256()
        let names = (FileManager.default.enumerator(atPath: url.path)?.allObjects as? [String]) ?? []
        for name in names.sorted() where !name.hasSuffix(".DS_Store") {
            autoreleasepool { all.update(data: Data("\(name)\n\(content(of: url.appendingPathComponent(name)))\n".utf8)) }
        }
        return text(all.finalize())
    }

    /// 読めないもの（フォルダなど）は、名前だけを指紋に入れる
    private static func content(of url: URL) -> String {
        (try? Data(contentsOf: url, options: .mappedIfSafe)).map(hex) ?? "読めない"
    }

    private static func hex(_ data: Data) -> String { text(SHA256.hash(data: data)) }

    private static func text(_ digest: SHA256.Digest) -> String { digest.map { String(format: "%02x", $0) }.joined() }
}
