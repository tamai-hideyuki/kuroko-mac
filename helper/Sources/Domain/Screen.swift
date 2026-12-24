/// つながっている画面1枚。座標は左上が原点で、下へ行くほど y が増える。
public struct Screen: Equatable {
    public let x, y, width, height: Double
    public let isBuiltIn: Bool

    public init(x: Double, y: Double, width: Double, height: Double, isBuiltIn: Bool) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
        self.isBuiltIn = isBuiltIn
    }

    public var midX: Double { x + width / 2 }
    public var midY: Double { y + height / 2 }
}

/// 本人が言う、画面の種類
public enum ScreenKind: String {
    case builtin, external

    /// 1枚に決まる時だけ返す。外付けが2枚ある時などは、当て推量せず nil。
    public func pick(from screens: [Screen]) -> Screen? {
        let found = screens.filter { $0.isBuiltIn == (self == .builtin) }
        return found.count == 1 ? found[0] : nil
    }
}
