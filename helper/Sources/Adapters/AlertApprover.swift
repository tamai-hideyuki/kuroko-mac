import AppKit
import Domain
import Ports

/// 確認の画面。Return は「やめる」にし、入力中の打ち間違いでOKにならないようにする。
public struct AlertApprover: Approver {
    public init() {}

    /// 出ている確認を閉じる。答えは「やめる」と同じになる
    public static func dismiss() {
        MainActor.assumeIsolated {
            guard NSApp.modalWindow != nil else { return }
            NSApp.stopModal(withCode: .abort)
            // stopModal は次の出来事が来るまで効かないので、空の出来事を送る
            if let event = NSEvent.otherEvent(
                with: .applicationDefined, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
                context: nil, subtype: 0, data1: 0, data2: 0) {
                NSApp.postEvent(event, atStart: true)
            }
        }
    }

    public func ask(_ question: Question, secondsLeft: @escaping () -> Double) -> Bool {
        let seconds = min(Question.seconds, secondsLeft())
        let deadline = Date().addingTimeInterval(seconds)
        return MainActor.assumeIsolated {
            let alert = NSAlert()
            alert.messageText = question.title
            alert.informativeText = question.note + "\n\(Int(seconds))秒答えがなければ、やめます。"
            alert.addButton(withTitle: "やめる").keyEquivalent = "\r"
            alert.addButton(withTitle: "OK").keyEquivalent = ""

            let scroll = NSTextView.scrollableTextView()
            scroll.frame = NSRect(x: 0, y: 0, width: 420, height: 160)
            if let view = scroll.documentView as? NSTextView {
                view.string = question.body
                view.isEditable = false
            }
            alert.accessoryView = scroll

            let timer = Timer(timeInterval: 0.5, repeats: true) { _ in
                if Date() >= deadline || secondsLeft() <= 0 { MainActor.assumeIsolated { NSApp.abortModal() } }
            }
            RunLoop.main.add(timer, forMode: .common)
            defer { timer.invalidate() }

            NSApp.activate(ignoringOtherApps: true)
            alert.window.level = .floating
            let answer = alert.runModal()
            alert.window.orderOut(nil)
            return answer == .alertSecondButtonReturn
        }
    }
}
