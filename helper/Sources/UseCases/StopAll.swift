import Domain
import Ports

public struct StopAll: ToolOperation {
    public let toolName = "stop_all"
    private let stop: StopSwitch

    public init(stop: StopSwitch) { self.stop = stop }

    public func target(_ args: [String: String]) -> String? { nil }

    public func prepare(_ args: [String: String]) -> Prepared { .ready(nil, run) }

    func run() -> Reply {
        stop.stop()
        return .done("全部止めました。解除できるのは本人だけです（Macのメニューバーの「停」から）。")
    }
}
