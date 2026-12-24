import Darwin
import Domain
import Foundation

/// 小窓の側。ヘルパーにつなぎ、確認を受け取って、本人の答えを返す。
public final class ApprovalLink {
    private let path: String
    private let lock = NSLock()
    private var helper: Int32?

    public init() {
        path = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/kuroko/window.sock").path
    }

    /// 確認が来たら、その中身で呼ぶ。閉じる時と、つながりが切れた時は nil
    public func start(_ show: @escaping (Asked?) -> Void) {
        Thread.detachNewThread { [self] in
            while true {
                if let socket = UnixSocket.connect(to: path) {
                    lock.withLock { helper = socket }
                    // メモの全文が届くので、大きめに読む
                    let lines = LineReader(socket, most: 8 * 1024 * 1024)
                    while let line = lines.next() {
                        guard let message = try? JSONDecoder().decode(ToWindow.self, from: line) else { continue }
                        DispatchQueue.main.async { show(message.ask) }
                    }
                    lock.withLock {
                        helper = nil
                        close(socket)
                    }
                    DispatchQueue.main.async { show(nil) }
                }
                sleep(1)
            }
        }
    }

    public func reply(_ id: String, ok: Bool) {
        lock.withLock {
            if let helper { _ = UnixSocket.send(Answer(id: id, ok: ok), to: helper) }
        }
    }
}
