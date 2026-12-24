// kurokoの様子と確認を、画面に浮かぶ小窓に出す。自分からは、Macも kuroko も動かさない。
// ヘルパーが落ちたことも知らせるため、別のアプリにする。
import Adapters
import AppKit
import Domain
import SwiftUI

/// 窓のどこをつかんでも動かせるようにする
final class DraggableView: NSHostingView<StatusView> {
    override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let place = "KurokoWindow"
    private let board = Board()
    private let sight = KurokoSight()
    private let link = ApprovalLink()
    /// 確認で伸びる前の場所
    private var before: NSRect?
    private var stretched = NSRect.zero
    private let queue = DispatchQueue(label: "local.kuroko.window")
    private var timer: DispatchSourceTimer?
    private var panel: NSPanel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: small),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true

        let view = DraggableView(rootView: StatusView(board: board))
        let menu = NSMenu()
        menu.addItem(withTitle: "小窓を閉じる", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        view.menu = menu
        view.sizingOptions = []
        panel.contentView = view
        panel.setContentSize(small)

        putBack(panel)
        panel.delegate = self
        panel.orderFrontRegardless()
        self.panel = panel
        startLooking()
        board.answer = { [weak self] id, ok in
            self?.link.reply(id, ok: ok)
            self?.show(nil)
        }
        link.start { [weak self] in self?.show($0) }
    }

    private var small: NSSize { NSSize(width: StatusView.width, height: StatusView.height(asking: false)) }

    /// 伸びている間の場所は覚えない
    func windowDidMove(_ notification: Notification) { if before == nil { panel?.saveFrame(usingName: place) } }

    /// 確認を出す。nil なら閉じて、元の大きさに戻す
    private func show(_ asked: Asked?) {
        guard let panel, board.asked != asked else { return }
        board.asked = asked
        if asked != nil {
            guard before == nil else { return }
            before = panel.frame
            var tall = panel.frame
            tall.size.height = StatusView.height(asking: true)
            tall.origin.y = panel.frame.maxY - tall.height
            if let screen = panel.screen?.visibleFrame { tall.origin.y = max(tall.origin.y, screen.minY) }
            panel.setFrame(tall, display: true)
            stretched = panel.frame
            panel.orderFrontRegardless()
        } else if let old = before {
            // 確認の間に動かしたら、その分だけずらす
            let moved = old.offsetBy(dx: panel.frame.minX - stretched.minX, dy: panel.frame.minY - stretched.minY)
            before = nil
            panel.setFrame(moved, display: true)
            panel.saveFrame(usingName: place)
        }
        panel.invalidateShadow()
    }

    /// 前に置いた場所へ。真ん中が画面の外（外したディスプレイなど）なら右下へ
    private func putBack(_ panel: NSPanel) {
        if panel.setFrameUsingName(place) {
            panel.setContentSize(small)
            let center = NSPoint(x: panel.frame.midX, y: panel.frame.midY)
            if NSScreen.screens.contains(where: { $0.visibleFrame.contains(center) }) { return }
        }
        guard let screen = NSScreen.main?.visibleFrame else { return }
        panel.setFrameOrigin(NSPoint(x: screen.maxX - panel.frame.width - 24, y: screen.minY + 24))
    }

    private func startLooking() {
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: 1, leeway: .milliseconds(200))
        timer.setEventHandler { [sight, board] in
            let status = WindowStatus(sight.look())
            DispatchQueue.main.async { if board.status != status { board.status = status } }
        }
        timer.resume()
        self.timer = timer
    }
}

// 小窓が2つあると、どちらに確認が出るか分からない
if RunningCopy.isLater() { exit(0) }

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
