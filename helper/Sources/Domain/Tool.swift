public struct Tool {
    public enum Risk { case low, medium, high }
    public enum Confirm { case notNeeded, conditional, beforeRun, everyTime, approvedByUser, runByUser }

    public let name: String
    public let risk: Risk
    public let confirm: Confirm

    public init(name: String, risk: Risk, confirm: Confirm) {
        self.name = name
        self.risk = risk
        self.confirm = confirm
    }
}
