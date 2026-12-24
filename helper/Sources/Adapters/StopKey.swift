import AppKit
import Carbon.HIToolbox

/// どのアプリが前にあっても効く停止キー。この方法は、キー操作の許可が要らない。
public final class StopKey {
    public static let name = "control＋option＋command＋K"

    private let pressed: () -> Void
    private var handler: EventHandlerRef?
    private var hotKey: EventHotKeyRef?

    public init(pressed: @escaping () -> Void) { self.pressed = pressed }

    /// ほかのアプリが同じキーを使っているなどで、登録できなければ false
    public func register() -> Bool {
        var kind = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let installed = InstallEventHandler(
            GetEventDispatcherTarget(),
            { _, _, data in
                guard let data else { return OSStatus(eventNotHandledErr) }
                Unmanaged<StopKey>.fromOpaque(data).takeUnretainedValue().pressed()
                return noErr
            },
            1, &kind, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard installed == noErr else { return false }

        let id = EventHotKeyID(signature: 0x6B75_726F, id: 1)
        return RegisterEventHotKey(
            UInt32(kVK_ANSI_K), UInt32(controlKey | optionKey | cmdKey), id, GetEventDispatcherTarget(), 0, &hotKey) == noErr
    }
}
