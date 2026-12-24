import Darwin
import Domain
import Foundation
import Security

/// 頼んできたプログラムの「直接の親」が、本物のClaudeアプリかを見る。
/// MCPサーバーはClaudeアプリが起動するので親がClaudeアプリになり、ターミナルのコマンドはならない。
public struct CallerCheck {
    private let folder = "/Applications/Claude.app/"
    private let requirement = "anchor apple generic and certificate leaf[subject.OU] = \"Q6L2SF6YDW\""

    public init() {}

    public func identify(_ pid: pid_t) -> Caller {
        guard let parent = parentPID(of: pid), let path = executablePath(of: parent) else { return .other("不明") }
        return path.hasPrefix(folder) && isSignedByAnthropic(parent) ? .claudeApp : .other(path)
    }

    private func parentPID(of pid: pid_t) -> pid_t? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size, info.pbi_ppid > 1 else { return nil }
        return pid_t(info.pbi_ppid)
    }

    private func executablePath(of pid: pid_t) -> String? {
        var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { return nil }
        return String(cString: buffer)
    }

    private func isSignedByAnthropic(_ pid: pid_t) -> Bool {
        var code: SecCode?
        let attributes = [kSecGuestAttributePid as String: NSNumber(value: pid)] as CFDictionary
        guard SecCodeCopyGuestWithAttributes(nil, attributes, [], &code) == errSecSuccess, let code else { return false }

        var rule: SecRequirement?
        guard SecRequirementCreateWithString(requirement as CFString, [], &rule) == errSecSuccess, let rule
        else { return false }
        return SecCodeCheckValidity(code, [], rule) == errSecSuccess
    }
}
