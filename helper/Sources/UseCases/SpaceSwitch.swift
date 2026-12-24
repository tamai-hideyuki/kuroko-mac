import Domain
import Ports

public struct SpaceSwitch: ToolOperation {
    public let toolName = "space_switch"
    private let switcher: SpaceSwitcher

    public init(switcher: SpaceSwitcher) { self.switcher = switcher }

    public func target(_ args: [String: String]) -> String? {
        guard let direction = args["direction"] else { return nil }
        return args["screen"].map { "\($0) の画面を \(direction)" } ?? direction
    }

    public func prepare(_ args: [String: String]) -> Prepared {
        guard let direction = args["direction"].flatMap(Direction.init(rawValue:))
        else { return .refused("向きは left か right で指定してください。") }
        guard switcher.isAllowed() else {
            return .refused("キーを送る許可がありません。本人に、メニューバーの「黒」から「キー操作の許可を求める」を選んでもらってください。")
        }
        var screen: Screen?
        if let word = args["screen"] {
            guard let kind = ScreenKind(rawValue: word)
            else { return .refused("画面は builtin か external で指定してください。") }
            guard switcher.movesScreensSeparately() else {
                return .refused("全部の画面が一緒に動く設定なので、画面を選べません。本人に、システム設定の「ディスプレイごとに個別の操作スペース」を確かめてもらってください。")
            }
            let screens = switcher.screens()
            guard let found = kind.pick(from: screens) else {
                return .refused("「\(word)」の画面を1枚に決められません（今は\(screens.count)枚）。本人に、画面のつなぎ方を確かめてもらってください。")
            }
            screen = found
        }
        return .ready(nil) {
            switcher.move(direction, on: screen)
            return .done("デスクトップを移るキーを送りました。動いたかは確かめていません（端にいる時は動きません）。")
        }
    }
}
