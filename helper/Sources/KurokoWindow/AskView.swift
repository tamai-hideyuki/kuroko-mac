import AppKit
import Domain
import SwiftUI

/// 確認。中身は全部見せ、長ければ中で送る。
struct AskView: View {
    let asked: Asked
    let answer: (Bool) -> Void
    /// 急に出たボタンを、別の所を押すつもりで押してしまわないよう、少し待つ
    @State private var ready = false
    @State private var shownAt = Date()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(asked.headline).font(.system(size: 15, weight: .bold)).fixedSize(horizontal: false, vertical: true)
            FullText(text: asked.fullText).frame(minHeight: 60, maxHeight: .infinity)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor)))
            Text(asked.note).font(.system(size: 13)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            TimelineView(.periodic(from: shownAt, by: 1)) { time in
                Text("あと\(left(at: time.date))秒で、やめます").font(.system(size: 13, weight: .medium)).monospacedDigit()
            }
            HStack(spacing: 8) {
                PushButton(title: "やめる", enabled: true) { answer(false) }
                PushButton(title: "OK", enabled: ready) { answer(true) }
            }
            .frame(height: 32)
        }
        .padding(EdgeInsets(top: 11, leading: 14, bottom: 10, trailing: 14))
        .task {
            try? await Task.sleep(nanoseconds: 700_000_000)
            ready = true
        }
    }

    private func left(at now: Date) -> Int {
        max(0, Int((asked.seconds - now.timeIntervalSince(shownAt)).rounded(.up)))
    }
}

private struct FullText: NSViewRepresentable {
    let text: String

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        if let view = scroll.documentView as? NSTextView {
            view.string = text
            view.font = .systemFont(ofSize: 14)
            view.textContainerInset = NSSize(width: 4, height: 6)
            view.isEditable = false
            view.isSelectable = false
        }
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {}
}

/// 小窓はつかんで動かせるので、SwiftUIのボタンだと押したことが伝わらない。AppKitのボタンを使う。
/// キーボードでは押せない。入力中の打ち間違いでOKにならない。
private struct PushButton: NSViewRepresentable {
    let title: String
    let enabled: Bool
    let press: () -> Void

    final class Button: NSButton {
        var press: () -> Void = {}
        // ほかのアプリを使っている時も、1回で押せるようにする
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        @objc func pressed() { press() }
    }

    func makeNSView(context: Context) -> Button {
        let button = Button()
        button.title = title
        button.bezelStyle = .regularSquare
        button.font = .systemFont(ofSize: 15, weight: .semibold)
        button.target = button
        button.action = #selector(Button.pressed)
        button.setContentHuggingPriority(.defaultLow, for: .horizontal)
        button.setContentHuggingPriority(.defaultLow, for: .vertical)
        return button
    }

    func updateNSView(_ button: Button, context: Context) {
        button.press = press
        button.isEnabled = enabled
    }
}
