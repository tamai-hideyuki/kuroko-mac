import CryptoKit
import Darwin
import Foundation
import Security

/// つないできたのが、ヘルパーと同じ証明書で署名した小窓かを見る。
public struct WindowCheck {
    public init() {}

    public func isOurs(_ socket: Int32) -> Bool {
        var token = audit_token_t()
        var size = socklen_t(MemoryLayout<audit_token_t>.size)
        guard getsockopt(socket, SOL_LOCAL, LOCAL_PEERTOKEN, &token, &size) == 0, let mine = ownCertificate()
        else { return false }

        var code: SecCode?
        let attributes = [kSecGuestAttributeAudit as String: withUnsafeBytes(of: &token) { Data($0) }] as CFDictionary
        guard SecCodeCopyGuestWithAttributes(nil, attributes, [], &code) == errSecSuccess, let code else { return false }

        var rule: SecRequirement?
        let text = "identifier \"local.kuroko.window\" and certificate leaf = H\"\(mine)\""
        guard SecRequirementCreateWithString(text as CFString, [], &rule) == errSecSuccess, let rule else { return false }
        return SecCodeCheckValidity(code, [], rule) == errSecSuccess
    }

    /// このヘルパーを署名した証明書の指紋
    private func ownCertificate() -> String? {
        var code: SecCode?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code else { return nil }
        var file: SecStaticCode?
        guard SecCodeCopyStaticCode(code, [], &file) == errSecSuccess, let file else { return nil }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(file, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let certificates = (info as? [String: Any])?[kSecCodeInfoCertificates as String] as? [SecCertificate],
              let leaf = certificates.first
        else { return nil }
        return Insecure.SHA1.hash(data: SecCertificateCopyData(leaf) as Data).map { String(format: "%02x", $0) }.joined()
    }
}
