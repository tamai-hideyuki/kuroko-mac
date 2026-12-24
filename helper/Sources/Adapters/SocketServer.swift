import Darwin
import Domain
import Foundation

/// 同じMacの同じ利用者からだけ、1接続につき1件の依頼を受ける。
/// 受け取りはすぐ、実行は1件ずつ。順番待ちの間も、相手が待てる残りの秒数を数える。
public final class SocketServer {
    public struct Failure: Error { public let step: String }
    private struct Request: Decodable {
        let tool: String
        let args: [String: String]?
    }

    private let path: String
    private let identify: (pid_t) -> Caller
    /// 最後の引数は、相手があと何秒待つか。切れていれば 0
    private let handle: (String, [String: String], Caller, @escaping () -> Double) -> Reply
    private let patience: TimeInterval
    private let maxBytes = 64 * 1024
    private let queue = DispatchQueue(label: "local.kuroko.requests")
    /// 一度に受け取っておく数。つなぎっぱなしの相手に、使える番号を使い切られないようにする
    private let slots = DispatchSemaphore(value: 16)

    public init(
        path: String,
        // サーバー（bridge.ts の TIMEOUT_MS）が待つ120秒より、実行の分だけ短くする
        patience: TimeInterval = 110,
        identify: @escaping (pid_t) -> Caller,
        handle: @escaping (String, [String: String], Caller, @escaping () -> Double) -> Reply
    ) {
        self.path = path
        self.patience = patience
        self.identify = identify
        self.handle = handle
    }

    public func start() throws {
        signal(SIGPIPE, SIG_IGN)
        let listener = socket(AF_UNIX, SOCK_STREAM, 0)
        guard listener >= 0 else { throw Failure(step: "socket") }

        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let bytes = path.utf8CString.map { UInt8(bitPattern: $0) }
        guard bytes.count <= MemoryLayout.size(ofValue: address.sun_path) else { throw Failure(step: "path") }
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: bytes) }

        unlink(path)
        let size = socklen_t(MemoryLayout<sockaddr_un>.size)
        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.bind(listener, $0, size) }
        }
        guard bound == 0 else { throw Failure(step: "bind") }
        guard chmod(path, 0o600) == 0 else { throw Failure(step: "chmod") }
        guard listen(listener, 8) == 0 else { throw Failure(step: "listen") }

        Thread.detachNewThread { [self] in
            while true {
                slots.wait()
                let client = accept(listener, nil, nil)
                if client < 0 {
                    slots.signal()
                    usleep(100_000)
                    continue
                }
                let deadline = Self.now + patience
                queue.async { [self] in
                    serve(client, until: deadline)
                    close(client)
                    slots.signal()
                }
            }
        }
    }

    private static var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    private static func secondsLeft(_ client: Int32, until deadline: TimeInterval) -> Double {
        // 読まずに覗く。0 なら、相手が切った
        var byte: UInt8 = 0
        let count = recv(client, &byte, 1, MSG_PEEK | MSG_DONTWAIT)
        if count == 0 || (count < 0 && ![EAGAIN, EWOULDBLOCK, EINTR].contains(errno)) { return 0 }
        return deadline - now
    }

    private func serve(_ client: Int32, until deadline: TimeInterval) {
        var user = uid_t()
        var group = gid_t()
        guard getpeereid(client, &user, &group) == 0, user == getuid() else { return }

        var pid = pid_t()
        var pidSize = socklen_t(MemoryLayout<pid_t>.size)
        guard getsockopt(client, SOL_LOCAL, LOCAL_PEERPID, &pid, &pidSize) == 0 else { return }
        let caller = identify(pid)

        var timeout = timeval(tv_sec: 5, tv_usec: 0)
        let size = socklen_t(MemoryLayout<timeval>.size)
        setsockopt(client, SOL_SOCKET, SO_RCVTIMEO, &timeout, size)
        setsockopt(client, SOL_SOCKET, SO_SNDTIMEO, &timeout, size)

        let reply: Reply
        if let line = readLine(client), let request = try? JSONDecoder().decode(Request.self, from: line) {
            // AppKitの状態は、メインスレッドで読む
            reply = DispatchQueue.main.sync {
                handle(request.tool, request.args ?? [:], caller) { Self.secondsLeft(client, until: deadline) }
            }
        } else {
            reply = .refused("依頼を読めませんでした。")
        }
        guard var data = try? JSONEncoder().encode(reply) else { return }
        data.append(0x0A)
        send(data, to: client)
    }

    private func readLine(_ client: Int32) -> Data? {
        var line = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while line.count <= maxBytes {
            let count = read(client, &buffer, buffer.count)
            guard count > 0 else { return nil }
            line.append(contentsOf: buffer[0..<count])
            if let end = line.firstIndex(of: 0x0A) { return Data(line[..<end]) }
        }
        return nil
    }

    private func send(_ data: Data, to client: Int32) {
        data.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            var sent = 0
            while sent < raw.count {
                let count = write(client, base + sent, raw.count - sent)
                guard count > 0 else { return }
                sent += count
            }
        }
    }
}
