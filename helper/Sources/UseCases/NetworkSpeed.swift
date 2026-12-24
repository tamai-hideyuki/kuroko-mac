import Domain
import Ports

public struct NetworkSpeed: ToolOperation {
    public let toolName = "network_speed"
    private let meter: SpeedMeter
    private let stop: StopSwitch

    public init(meter: SpeedMeter, stop: StopSwitch) {
        self.meter = meter
        self.stop = stop
    }

    public func target(_ args: [String: String]) -> String? { nil }

    public func prepare(_ args: [String: String]) -> Prepared {
        .ready(nil) {
            switch meter.measure(shouldStop: stop.isStopped) {
            case .measured(let down, let up): return .done(["down": down, "up": up])
            case .stopped: return .refused("測っている途中で、本人が止めました。")
            case .timedOut: return .refused("時間がかかりすぎたので、測るのをやめました。")
            case .failed: return .refused("測れませんでした。ネットにつながっているか、本人に確かめてもらってください。")
            }
        }
    }
}
