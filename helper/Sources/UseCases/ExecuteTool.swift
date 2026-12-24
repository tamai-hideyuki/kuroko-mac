import Domain
import Ports

public enum Prepared {
    case refused(String)
    /// 何も変えずに返す答え（候補が2つ以上ある時の一覧など）。確認はしない
    case answer(Reply)
    /// 確認の要る道具は Question を付ける。「条件つき」の道具は、確認が要る時だけ付ける。OKの後は、見せた時に決めた相手と内容のまま、この処理だけを動かす。
    case ready(Question?, () -> Reply)
}

public protocol ToolOperation {
    var toolName: String { get }
    /// 記録に残す相手。文章の中身など、残したくないものは返さない。
    func target(_ args: [String: String]) -> String?
    /// 引数を調べ、実行する中身を決める。ここでは何も変えない。
    func prepare(_ args: [String: String]) -> Prepared
}

/// macOSに届く道は、ここ1本だけ。
public struct ExecuteTool {
    private let catalog: [Tool]
    private let operations: [ToolOperation]
    private let stop: StopSwitch
    private let integrity: Integrity
    private let lock: ScreenLock
    private let approver: Approver
    private let log: ActionLog

    public init(
        catalog: [Tool], operations: [ToolOperation], stop: StopSwitch, integrity: Integrity, lock: ScreenLock,
        approver: Approver, log: ActionLog
    ) {
        self.catalog = catalog
        self.operations = operations
        self.stop = stop
        self.integrity = integrity
        self.lock = lock
        self.approver = approver
        self.log = log
    }

    /// どの答えも、キーらしい文字を伏せてから返す。
    /// secondsLeft は、頼んだ相手があと何秒待つか。相手が諦めた後に動くと、失敗と伝わったのに実行され、やり直しで二重になる
    public func execute(
        _ name: String, _ args: [String: String], from caller: Caller, secondsLeft: @escaping () -> Double
    ) -> Reply {
        run(name, args, from: caller, secondsLeft: secondsLeft).redacted
    }

    private func run(
        _ name: String, _ args: [String: String], from caller: Caller, secondsLeft: @escaping () -> Double
    ) -> Reply {
        if case .other(let parent) = caller { return refuse(name, parent, "Claudeアプリ以外からの頼みは受けません。") }

        guard let tool = catalog.first(where: { $0.name == name }),
              let operation = operations.first(where: { $0.toolName == name })
        else { return refuse(name, nil, "登録されていない道具です。") }

        let target = operation.target(args).map(Redactor.redact)

        // 止めることだけは、ロック中でも、記録を書けなくても通す
        if let stopAll = operation as? StopAll {
            let reply = stopAll.run()
            try? log.write(tool: name, target: target, event: "stopped")
            return reply
        }

        if stop.isStopped() { return refuse(name, target, Self.stopped) }
        if secondsLeft() <= 0 { return refuse(name, target, Self.tooLate) }
        if lock.isLocked() { return refuse(name, target, "画面がロックされているので実行しません。") }
        guard integrity.changes().isEmpty else {
            return refuse(name, target, "kurokoの部品や設定が、前に確かめた時と変わっているので実行しません。本人に、Macのメニューバーの「変」から確かめてもらってください。")
        }

        let question: Question?
        let action: () -> Reply
        switch operation.prepare(args) {
        case .refused(let reason): return refuse(name, target, reason)
        case .answer(let reply):
            do { try log.write(tool: name, target: target, event: "answered") } catch { return .refused("記録を書けないので実行しません。") }
            return reply
        case .ready(let shown, let run):
            question = shown
            action = run
        }

        // OKは、この1回のこの内容にだけ効く。使い回さない。
        switch tool.confirm {
        case .notNeeded:
            break
        case .conditional:
            if let question, let reason = reasonToStop(question, secondsLeft) { return refuse(name, target, reason) }
        case .beforeRun, .everyTime:
            guard let question else { return refuse(name, target, "確認の文を作れないので実行しません。") }
            if let reason = reasonToStop(question, secondsLeft) { return refuse(name, target, reason) }
        case .approvedByUser, .runByUser:
            return refuse(name, target, "この種類の確認はまだ作っていないので実行しません。")
        }

        // 調べている間や、OKを待つ間に、相手が諦めたかもしれない
        if secondsLeft() <= 0 { return refuse(name, target, Self.tooLate) }
        do { try log.write(tool: name, target: target, event: "start") } catch { return .refused("記録を書けないので実行しません。") }
        let reply = action()
        do { try log.write(tool: name, target: target, event: reply.ok ? "done" : "failed") } catch {
            return .refused("実行しましたが、結果を記録できませんでした。")
        }
        return reply
    }

    private static let stopped = "本人が停止中にしているので実行しません。解除できるのは本人だけです（Macのメニューバーの「停」から）。"

    private static let tooLate = "順番を待つ間などに時間が過ぎたので、実行しませんでした。1件ずつ頼み直してください。"
    /// 残りがこれより短ければ、中身を読んで答える時間がないので聞かない
    private static let leastSecondsToAnswer: Double = 15

    /// 本人に聞き、進んでよければ nil
    private func reasonToStop(_ question: Question, _ secondsLeft: @escaping () -> Double) -> String? {
        guard secondsLeft() >= Self.leastSecondsToAnswer else { return Self.tooLate }
        let approved = approver.ask(question, secondsLeft: secondsLeft)
        if stop.isStopped() { return Self.stopped }
        guard approved else { return "本人のOKがなかったので実行しませんでした。" }
        return lock.isLocked() ? "確認の間に画面がロックされたので実行しません。" : nil
    }

    private func refuse(_ name: String, _ target: String?, _ reason: String) -> Reply {
        // 何も実行しないので、記録に失敗しても断る答えは変わらない
        try? log.write(tool: name, target: target, event: "refused")
        return .refused(reason)
    }
}
