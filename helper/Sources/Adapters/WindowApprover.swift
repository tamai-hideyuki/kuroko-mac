import Darwin
import Domain
import Foundation
import Ports

/// 小窓が開いていれば小窓で、なければ今までの確認の画面で、本人に聞く。
/// 本物の小窓からの、その1回の番号が付いた答えだけを受け取る。
public final class WindowApprover: Approver {
    private let path: String
    private let trusts: (Int32) -> Bool
    private let fallback: Approver
    private let wait: () -> Void
    private let seconds: TimeInterval

    private let lock = NSLock()
    private var window: Int32?
    private var waitingFor: String?
    private var answer: Bool?

    public init(
        path: String, trusts: @escaping (Int32) -> Bool, fallback: Approver, seconds: TimeInterval = Question.seconds,
        wait: (() -> Void)? = nil
    ) {
        self.path = path
        self.trusts = trusts
        self.fallback = fallback
        self.seconds = seconds
        self.wait = wait ?? MainEvents.handle
    }

    /// 始められなければ false。その時も、今までの確認の画面で聞ける
    @discardableResult
    public func start() -> Bool {
        guard let listener = UnixSocket.listen(at: path) else { return false }
        Thread.detachNewThread { [self] in
            while true {
                let client = accept(listener, nil, nil)
                if client < 0 {
                    usleep(100_000)
                } else if trusts(client) {
                    UnixSocket.prepare(client)
                    Thread.detachNewThread { [self] in serve(client) }
                } else {
                    close(client)
                }
            }
        }
        return true
    }

    public var hasWindow: Bool { lock.withLock { window != nil } }

    public func ask(_ question: Question, secondsLeft: @escaping () -> Double) -> Bool {
        let seconds = min(self.seconds, secondsLeft())
        let asked = Asked(
            id: UUID().uuidString, title: question.title, body: question.body, note: question.note,
            seconds: seconds)
        let sent = lock.withLock { () -> Bool in
            guard tell(ToWindow(ask: asked)) else { return false }
            waitingFor = asked.id
            answer = nil
            return true
        }
        guard sent else { return fallback.ask(question, secondsLeft: secondsLeft) }

        let deadline = Date().addingTimeInterval(seconds)
        while lock.withLock({ answer == nil }), Date() < deadline, secondsLeft() > 0 { wait() }
        return lock.withLock {
            let approved = answer == true
            waitingFor = nil
            answer = nil
            _ = tell(ToWindow(ask: nil))
            return approved
        }
    }

    /// 出ている確認を閉じる。答えは「やめる」と同じになる
    public func dismiss() {
        lock.withLock { if waitingFor != nil { answer = false } }
    }

    /// lock の中で呼ぶ。送りきれなければ、途中で切れた行が残るので、そのつながりは捨てる。小窓は自分でつなぎ直す
    private func tell(_ message: ToWindow) -> Bool {
        guard let window else { return false }
        if UnixSocket.send(message, to: window) { return true }
        shutdown(window, SHUT_RDWR)
        self.window = nil
        return false
    }

    private func serve(_ client: Int32) {
        // 先につながった小窓だけを相手にする。入れ替えると、2つ動いた時に追い出し合い、出ている確認も消える
        let isFirst = lock.withLock { () -> Bool in
            guard window == nil else { return false }
            window = client
            return true
        }
        guard isFirst else {
            close(client)
            return
        }
        let lines = LineReader(client, most: 1024)
        while let line = lines.next() {
            guard let reply = try? JSONDecoder().decode(Answer.self, from: line) else { continue }
            lock.withLock {
                if window == client, reply.id == waitingFor, answer == nil { answer = reply.ok }
            }
        }
        lock.withLock {
            if window == client {
                window = nil
                if waitingFor != nil, answer == nil { answer = false }
            }
            close(client)
        }
    }
}
