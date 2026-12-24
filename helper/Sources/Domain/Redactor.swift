import Foundation

/// キーやパスワードらしい文字を伏せる。見た目で探すので、見逃しも、伏せすぎもある。防壁ではなく補助。
public enum Redactor {
    public static let mask = "〔伏せ字〕"

    /// 上から順に当てる。残す部分は $1
    private static let rules: [(pattern: String, replacement: String)] = [
        // 秘密鍵のかたまり。終わりの印がなければ最後まで
        (#"-----BEGIN [A-Z ]*PRIVATE KEY-----[\s\S]*?(?:-----END [A-Z ]*PRIVATE KEY-----|\z)"#, mask),
        // URLに埋め込んだ名前とパスワード、「?」「#」より後ろ
        (#"(://)[^/\s@]+@"#, "$1\(mask)@"),
        (#"(https?://[\x21\x22\x24-\x3E\x40-\x7E]+)[?#][\x21-\x7E]*"#, "$1?\(mask)"),
        // 決まった形のトークン（OpenAI・Anthropic、GitHub、Slack、AWS、Google、JWT）
        (#"(?:sk-|gh[opsur]_|github_pat_|xox[a-z]-|AKIA|AIza)[A-Za-z0-9_-]{10,}"#, mask),
        (#"eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+(?:\.[A-Za-z0-9_-]*)?"#, mask),
        (#"(?i)(bearer )[A-Za-z0-9._~+/=-]{8,}"#, "$1\(mask)"),
        // 「password: …」「API_TOKEN=…」「パスワード：…」の右側
        (#"(?i)((?:password|passwd|pwd|secret|token|api[ _-]?key|パスワード|暗証番号|APIキー|トークン|秘密鍵)[A-Za-z0-9_-]*["']?[ \t]*[=:：＝][ \t]*["']?)(?!bearer )[^\s"',]+"#, "$1\(mask)"),
        // 英字と数字が混ざって24文字以上続くもの
        (#"(?<![A-Za-z0-9_+=])(?=[A-Za-z_+=]*[0-9])(?=[0-9_+=]*[A-Za-z])[A-Za-z0-9_+=]{24,}"#, mask),
    ]

    public static func redact(_ text: String) -> String {
        rules.reduce(text) {
            $0.replacingOccurrences(of: $1.pattern, with: $1.replacement, options: .regularExpression)
        }
    }
}
