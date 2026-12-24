/// ヘルパーに頼んできた相手
public enum Caller: Equatable {
    case claudeApp
    /// それ以外。値は、頼んできたプログラムを起動した親の場所（記録用）
    case other(String)
}
