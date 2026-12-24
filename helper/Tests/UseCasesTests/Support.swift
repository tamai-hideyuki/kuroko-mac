import Domain
import Ports
import UseCases

extension ToolOperation {
    /// 確認を通ったものとして動かす
    func run(_ args: [String: String]) -> Reply {
        switch prepare(args) {
        case .refused(let reason): return .refused(reason)
        case .answer(let reply): return reply
        case .ready(_, let action): return action()
        }
    }
}

final class FakeStop: StopSwitch {
    var stopped = false
    func isStopped() -> Bool { stopped }
    func stop() { stopped = true }
}

struct FakeIntegrity: Integrity {
    var changed: [String] = []
    func changes() -> [String] { changed }
}

extension ExecuteTool {
    /// 相手がずっと待っているものとして動かす
    func execute(_ name: String, _ args: [String: String], from caller: Caller) -> Reply {
        execute(name, args, from: caller, secondsLeft: { .infinity })
    }
}
