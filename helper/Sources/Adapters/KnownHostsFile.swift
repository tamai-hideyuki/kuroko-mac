import Foundation
import Ports

/// 1行に1サイト。読めなければ「知らないサイト」として扱い、確認を出す。
public struct KnownHostsFile: KnownHosts {
    private let file: URL
    private let onAdd: () -> Void

    public init(file: URL, onAdd: @escaping () -> Void) {
        self.file = file
        self.onAdd = onAdd
    }

    private var hosts: [String] {
        ((try? String(contentsOf: file, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    public func contains(_ host: String) -> Bool { hosts.contains(host) }

    public func add(_ host: String) {
        let text = (hosts + [host]).joined(separator: "\n") + "\n"
        // 書けなければ、次も確認が出るだけ
        try? text.write(to: file, atomically: true, encoding: .utf8)
        onAdd()
    }
}
