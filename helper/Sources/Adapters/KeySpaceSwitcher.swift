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

    /// システム設定の「ディスプレイごとに個別の操作スペース」。変えていなければオン
    public func movesScreensSeparately() -> Bool {
        !CFPreferencesGetAppBooleanValue("spans-displays" as CFString, "com.apple.spaces" as CFString, nil)
    }

    public func screens() -> [Screen] {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(UInt32(ids.count), &ids, &count) == .success else { return [] }
        return ids.prefix(Int(count)).map { id in
            let frame = CGDisplayBounds(id)
            return Screen(
                x: Double(frame.minX), y: Double(frame.minY), width: Double(frame.width), height: Double(frame.height),
                isBuiltIn: CGDisplayIsBuiltin(id) != 0)
        }
    }

    /// macOSはカーソルのある画面を動かすので、画面を選ぶ時は、送る間だけカーソルを移す。
    public func move(_ direction: Direction, on screen: Screen?) {
        guard let screen, let before = CGEvent(source: nil)?.location, !contains(screen, before) else {
            sendKey(direction)
            return
        }
        let center = CGPoint(x: screen.midX, y: screen.midY)
        moveCursor(to: center)
        usleep(50_000)
        sendKey(direction)
        // 早く戻すと、元の画面が動くおそれがある
        usleep(250_000)
        // 待つ間に本人がマウスを動かしていたら、戻さない
        guard let now = CGEvent(source: nil)?.location, abs(now.x - center.x) < 2, abs(now.y - center.y) < 2 else { return }
        moveCursor(to: before)
    }

    private func contains(_ screen: Screen, _ point: CGPoint) -> Bool {
        CGRect(x: screen.x, y: screen.y, width: screen.width, height: screen.height).contains(point)
    }

    private func moveCursor(to point: CGPoint) {
        CGEvent(
            mouseEventSource: CGEventSource(stateID: .hidSystemState), mouseType: .mouseMoved,
            mouseCursorPosition: point, mouseButton: .left
        )?.post(tap: .cghidEventTap)
    }

    private func sendKey(_ direction: Direction) {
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
