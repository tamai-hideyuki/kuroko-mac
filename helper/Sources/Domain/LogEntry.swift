/// 操作の記録の1行
public struct LogEntry: Equatable {
    /// このMacの時刻で「12/23 13:20」の形
    public let time: String
    public let tool: String
    public let target: String?
    public let event: String

    public init(time: String, tool: String, target: String?, event: String) {
        self.time = time
        self.tool = tool
        self.target = target
        self.event = event
    }
}
