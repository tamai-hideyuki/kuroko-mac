import Domain
import Ports

public struct SpaceSwitch: ToolOperation {
    public let toolName = "space_switch"
    private let switcher: SpaceSwitcher

    public init(switcher: SpaceSwitcher) { self.switcher = switcher }

    public func target(_ args: [String: String]) -> String? { args["direction"] }

    public func prepare(_ args: [String: String]) -> Prepared {
        guard let direction = args["direction"].flatMap(Direction.init(rawValue:))
        else { return .refused("向きは left か right で指定してください。") }
        guard switcher.isAllowed() else {
            return .refused("キーを送る許可がありません。本人に、メニューバーの「黒」から「キー操作の許可を求める」を選んでもらってください。")
        }
        return .ready(nil) {
            switcher.move(direction)
            return .done("デスクトップを移るキーを送りました。動いたかは確かめていません（端にいる時は動きません）。")
        }
    }
}
