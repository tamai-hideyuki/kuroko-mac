import Foundation
import Ports

/// macOS標準の networkQuality で測る。
public struct NetworkQualityCommand: SpeedMeter {
    /// 呼ぶ側が待ちきれなくなる前にやめる
    private let seconds: TimeInterval = 45

    public init() {}

    public func measure(shouldStop: () -> Bool) -> SpeedResult {
        // 出力が多くても詰まらないよう、いったんファイルに受ける
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        guard FileManager.default.createFile(atPath: file.path, contents: nil, attributes: [.posixPermissions: 0o600]),
              let output = try? FileHandle(forWritingTo: file)
        else { return .failed }
        defer {
            try? output.close()
            try? FileManager.default.removeItem(at: file)
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/networkQuality")
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return .failed }

        let deadline = Date().addingTimeInterval(seconds)
        while process.isRunning {
            if shouldStop() { return end(process, .stopped) }
            if Date() > deadline { return end(process, .timedOut) }
            MainEvents.handle()
        }
        guard process.terminationStatus == 0, let text = try? String(contentsOf: file, encoding: .utf8) else { return .failed }
        return Self.parse(text)
    }

    private func end(_ process: Process, _ result: SpeedResult) -> SpeedResult {
        process.terminate()
        return result
    }

    /// 「Downlink capacity: 115.972 Mbps」の行を読む。古い macOS では Download と書かれる。
    /// JSONでも出せるが、説明書の単位（バイト）と実際の値が合わない疑いがあるので、単位の付いた文字を使う。
    public static func parse(_ text: String) -> SpeedResult {
        guard let down = speed("Down", in: text), let up = speed("Up", in: text) else { return .failed }
        return .measured(down: down, up: up)
    }

    private static func speed(_ way: String, in text: String) -> String? {
        let pattern = "\(way)(?:link|load) capacity: *[0-9.]+ *[KMG]?bps"
        guard let line = text.range(of: pattern, options: .regularExpression),
              let value = text[line].split(separator: ":").last
        else { return nil }
        return value.trimmingCharacters(in: .whitespaces)
    }
}
