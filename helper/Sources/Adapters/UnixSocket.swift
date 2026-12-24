import Darwin
import Foundation

/// Macの中だけで使う通り道。1行に1件、JSONで送る。
enum UnixSocket {
    static func listen(at path: String) -> Int32? {
        unlink(path)
        return open(path) { Darwin.bind($0, $1, $2) == 0 && chmod(path, 0o600) == 0 && Darwin.listen($0, 4) == 0 }
    }

    static func connect(to path: String) -> Int32? {
        open(path) { Darwin.connect($0, $1, $2) == 0 }
    }

    /// 相手が受け取らなくても待ち続けない。送りきれなければ false
    static func send<T: Encodable>(_ value: T, to socket: Int32) -> Bool {
        guard var data = try? JSONEncoder().encode(value) else { return false }
        data.append(0x0A)
        return data.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return false }
            var sent = 0
            while sent < raw.count {
                let count = write(socket, base + sent, raw.count - sent)
                guard count > 0 else { return false }
                sent += count
            }
            return true
        }
    }

    private static func open(_ path: String, _ use: (Int32, UnsafePointer<sockaddr>, socklen_t) -> Bool) -> Int32? {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let bytes = path.utf8CString.map { UInt8(bitPattern: $0) }
        guard bytes.count <= MemoryLayout.size(ofValue: address.sun_path) else { return nil }
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: bytes) }

        let socket = Darwin.socket(AF_UNIX, SOCK_STREAM, 0)
        guard socket >= 0 else { return nil }
        prepare(socket)
        let done = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { use(socket, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        if done { return socket }
        close(socket)
        return nil
    }

    /// 相手が閉じた後に書いても、アプリごと落ちないようにする
    static func prepare(_ socket: Int32) {
        var on: Int32 = 1
        setsockopt(socket, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
        var timeout = timeval(tv_sec: 2, tv_usec: 0)
        setsockopt(socket, SOL_SOCKET, SO_SNDTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
    }
}

/// 1行ずつ読む。相手が閉じたか、長すぎる時は nil
final class LineReader {
    private let socket: Int32
    private let most: Int
    private var rest = Data()

    init(_ socket: Int32, most: Int) {
        self.socket = socket
        self.most = most
    }

    func next() -> Data? {
        var buffer = [UInt8](repeating: 0, count: 4096)
        while true {
            if let end = rest.firstIndex(of: 0x0A) {
                let line = Data(rest[..<end])
                rest = Data(rest[(end + 1)...])
                return line
            }
            guard rest.count <= most else { return nil }
            let count = read(socket, &buffer, buffer.count)
            guard count > 0 else { return nil }
            rest.append(contentsOf: buffer[0..<count])
        }
    }
}
