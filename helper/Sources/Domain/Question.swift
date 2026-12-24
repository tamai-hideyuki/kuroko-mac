/// 実行の前に、本人の画面に出す確認。実際の引数から作る。
public struct Question: Equatable {
    /// 答えを待つ秒数。過ぎたら「やめる」。順番待ちが長かった時は、頼んだ相手が待つ残りの秒数まで縮める
    public static let seconds: Double = 90

    public let title: String
    public let body: String
    public let note: String

    public init(title: String, body: String, note: String) {
        self.title = title
        self.body = body
        self.note = note
    }
}
