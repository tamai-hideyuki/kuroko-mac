import AppKit
import ApplicationServices
import Domain
import Ports

public struct KeySpaceSwitcher: SpaceSwitcher {
    public init() {}

    public func isAllowed() -> Bool { AXIsProcessTrusted() }

    /// 許可を求める画面を出す。本人がメニューから選んだ時だけ使う。
    public func askPermission() {
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    public func move(_ direction: Direction) {
        let key: CGKeyCode = direction == .left ? 123 : 124
        let source = CGEventSource(stateID: .hidSystemState)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: down)
            // 実物の矢印キーには fn とテンキーの印も付くので、合わせる
            event?.flags = [.maskControl, .maskSecondaryFn, .maskNumericPad]
            event?.post(tap: .cghidEventTap)
        }
    }
}
