// 第0段階の2と4「権限を専用アプリだけに付けられるか」「自作アプリでクリップボードを読むと確認が出るか」を見るためのアプリ。
// ボタンを押した時だけ動く。クリップボードの中身は表示も保存もせず、文字数だけを出す。
import AppKit
import ApplicationServices

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let permission = NSTextField(labelWithString: "")
    private let result = NSTextField(wrappingLabelWithString: "ここに結果が出ます")
    private var window: NSWindow?
    private var timer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let stack = NSStackView(views: [
            permission,
            NSButton(title: "1. 許可を求める", target: self, action: #selector(askPermission)),
            NSButton(title: "2. 右のデスクトップへ", target: self, action: #selector(moveRight)),
            NSButton(title: "3. 左のデスクトップへ", target: self, action: #selector(moveLeft)),
            NSButton(title: "4. クリップボードの文字数を見る", target: self, action: #selector(countClipboard)),
            result,
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 280),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "kuroko お試し：権限"
        window.isReleasedWhenClosed = false
        window.contentView = stack
        window.center()
        window.makeKeyAndOrderFront(nil)
        self.window = window
        NSApp.activate(ignoringOtherApps: true)

        showPermission()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.showPermission()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    private func showPermission() {
        permission.stringValue = "このアプリへの許可: " + (AXIsProcessTrusted() ? "あり" : "なし")
    }

    @objc private func askPermission() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        let trusted = AXIsProcessTrustedWithOptions(options)
        result.stringValue = trusted ? "すでに許可されています" : "許可を求めました。画面が出なければ、それも結果です"
    }

    @objc private func moveRight() { sendControlArrow(124, "右") }
    @objc private func moveLeft() { sendControlArrow(123, "左") }

    private func sendControlArrow(_ key: CGKeyCode, _ name: String) {
        let source = CGEventSource(stateID: .hidSystemState)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: down)
            // 実物の矢印キーには fn とテンキーの印も付くので、合わせる
            event?.flags = [.maskControl, .maskSecondaryFn, .maskNumericPad]
            event?.post(tap: .cghidEventTap)
        }
        result.stringValue = "control＋\(name)矢印を送りました（動いたかは画面で確かめる）"
    }

    @objc private func countClipboard() {
        let count = NSPasteboard.general.string(forType: .string)?.count
        result.stringValue = count.map { "読めました: \($0)文字（中身は表示しません）" } ?? "読めませんでした（空、文字以外、または拒否）"
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
