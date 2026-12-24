import AppKit

enum MainEvents {
    /// 待っている間も、停止キーとメニューが効くようにする
    static func handle() {
        MainActor.assumeIsolated {
            if let event = NSApp.nextEvent(matching: .any, until: Date().addingTimeInterval(0.1), inMode: .default, dequeue: true) {
                NSApp.sendEvent(event)
            }
        }
    }
}
