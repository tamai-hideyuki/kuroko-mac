import Foundation

public enum AppleScript {
    enum Outcome { case answer(NSAppleEventDescriptor), notAllowed, failed(Int) }

    static func run(_ source: String) -> Outcome {
        var error: NSDictionary?
        let answer = NSAppleScript(source: source)?.executeAndReturnError(&error)
        if let error {
            let code = error[NSAppleScript.errorNumber] as? Int ?? 0
            return code == -1743 ? .notAllowed : .failed(code)
        }
        guard let answer else { return .failed(0) }
        return .answer(answer)
    }

    /// 文章がスクリプトの命令として読まれないよう、文字列の中に閉じ込める
    public static func literal(_ text: String) -> String {
        "\"" + text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }
}

extension NSAppleEventDescriptor {
    var items: [NSAppleEventDescriptor] {
        numberOfItems > 0 ? (1...numberOfItems).compactMap { atIndex($0) } : []
    }
}
