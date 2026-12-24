import Foundation
import Ports

/// 停止中の印をファイルに残し、ヘルパーを開き直しても止まったままにする。
public final class StopFile: StopSwitch {
    /// 止まった時と解除された時に呼ぶ
    public var onChange: () -> Void = {}
    private let file: URL
    private var stopped = false

    public init(file: URL) { self.file = file }

    public func isStopped() -> Bool { stopped || FileManager.default.fileExists(atPath: file.path) }

    public func stop() {
        // ファイルを書けなくても、動いている間は止める
        stopped = true
        FileManager.default.createFile(atPath: file.path, contents: nil, attributes: [.posixPermissions: 0o600])
        onChange()
    }

    /// 印を消せなければ、止まったままになる
    public func release() {
        try? FileManager.default.removeItem(at: file)
        stopped = false
        onChange()
    }
}
