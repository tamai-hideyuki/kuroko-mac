@testable import Adapters
import Domain
import Ports
import XCTest

private extension Approver {
    func ask(_ question: Question) -> Bool { ask(question, secondsLeft: { .infinity }) }
}

final class WindowApproverTests: XCTestCase {
    private final class Alert: Approver {
        var asked = 0
        func ask(_ question: Question, secondsLeft: @escaping () -> Double) -> Bool {
            asked += 1
            return false
        }
    }

    private let question = Question(title: "消す？", body: "1行目\n2行目", note: "")
    private let alert = Alert()

    private func make(trusted: Bool = true, seconds: TimeInterval = 3) -> (WindowApprover, String) {
        let path = NSTemporaryDirectory() + "k\(UInt32.random(in: 0...UInt32.max)).sock"
        let approver = WindowApprover(
            path: path, trusts: { _ in trusted }, fallback: alert, seconds: seconds, wait: { usleep(5_000) })
        XCTAssertTrue(approver.start())
        return (approver, path)
    }

    /// 小窓の代わり。確認が来たら answer を呼ぶ
    private func openWindow(_ approver: WindowApprover, _ path: String, answer: @escaping (Int32, Asked) -> Void) throws {
        let socket = try XCTUnwrap(UnixSocket.connect(to: path))
        Thread.detachNewThread {
            let lines = LineReader(socket, most: 100_000)
            while let line = lines.next() {
                if let asked = (try? JSONDecoder().decode(ToWindow.self, from: line))?.ask { answer(socket, asked) }
            }
        }
        for _ in 0..<200 where !approver.hasWindow { usleep(5_000) }
    }

    func test小窓の答えに従う() throws {
        for ok in [true, false] {
            let (approver, path) = make()
            try openWindow(approver, path) { socket, asked in
                XCTAssertEqual(asked.body, "1行目\n2行目")
                _ = UnixSocket.send(Answer(id: asked.id, ok: ok), to: socket)
            }
            XCTAssertEqual(approver.ask(question), ok)
        }
        XCTAssertEqual(alert.asked, 0)
    }

    func test違う番号のOKは効かない() throws {
        let (approver, path) = make(seconds: 0.3)
        try openWindow(approver, path) { socket, _ in _ = UnixSocket.send(Answer(id: "前の番号", ok: true), to: socket) }
        XCTAssertFalse(approver.ask(question))
    }

    func test小窓が閉じたらやめる() throws {
        let (approver, path) = make()
        try openWindow(approver, path) { socket, _ in shutdown(socket, SHUT_RDWR) }
        XCTAssertFalse(approver.ask(question))
        XCTAssertEqual(alert.asked, 0)
    }

    func test送りきれない小窓は捨てて今までの画面で聞く() throws {
        let (approver, path) = make()
        // つなぐだけで、読まない
        let socket = try XCTUnwrap(UnixSocket.connect(to: path))
        for _ in 0..<200 where !approver.hasWindow { usleep(5_000) }
        XCTAssertTrue(approver.hasWindow)

        let long = Question(title: "読む？", body: String(repeating: "あ", count: 1_000_000), note: "")
        XCTAssertFalse(approver.ask(long))
        XCTAssertEqual(alert.asked, 1)
        XCTAssertFalse(approver.hasWindow)
        close(socket)
    }

    func test2つ目の小窓がつながっても出ている確認は消えない() throws {
        let (approver, path) = make()
        try openWindow(approver, path) { socket, asked in
            // 確認が出ている間に、別の小窓がつながる
            let second = UnixSocket.connect(to: path)
            XCTAssertNotNil(second)
            usleep(200_000)
            _ = UnixSocket.send(Answer(id: asked.id, ok: true), to: socket)
        }
        XCTAssertTrue(approver.ask(question))
        XCTAssertEqual(alert.asked, 0)
    }

    func test相手が待つのをやめたら確認を閉じる() throws {
        let (approver, path) = make()
        try openWindow(approver, path) { _, _ in }
        let start = Date()
        XCTAssertFalse(approver.ask(question, secondsLeft: { Date().timeIntervalSince(start) < 0.2 ? 60 : 0 }))
        XCTAssertLessThan(Date().timeIntervalSince(start), 2)
    }

    func test停止したらやめる() throws {
        let (approver, path) = make()
        try openWindow(approver, path) { _, _ in approver.dismiss() }
        XCTAssertFalse(approver.ask(question))
    }

    func test小窓がないか本物でなければ今までの画面で聞く() throws {
        let (none, _) = make()
        _ = none.ask(question)
        XCTAssertEqual(alert.asked, 1)

        let (untrusted, path) = make(trusted: false)
        XCTAssertNotNil(UnixSocket.connect(to: path))
        usleep(100_000)
        XCTAssertFalse(untrusted.hasWindow)
        _ = untrusted.ask(question)
        XCTAssertEqual(alert.asked, 2)
    }
}
