import Domain
import SwiftUI

final class Board: ObservableObject {
    @Published var status: WindowStatus?
    @Published var asked: Asked?
    /// 番号と、OKかどうか
    var answer: (String, Bool) -> Void = { _, _ in }
}

struct StatusView: View {
    @ObservedObject var board: Board

    static let width: CGFloat = 320
    /// 確認の時は、中身を読めるように伸びる
    static func height(asking: Bool) -> CGFloat { asking ? 500 : 290 }

    var body: some View {
        VStack(spacing: 0) {
            Curtain(band: 20).frame(height: 10)
            StageView(title: title, scene: scene).frame(height: 110)
            Group {
                if let asked = board.asked {
                    AskView(asked: asked) { board.answer(asked.id, $0) }.id(asked.id)
                } else {
                    words
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            Divider()
            lamps.frame(height: 34)
        }
        .frame(width: Self.width, height: Self.height(asking: board.asked != nil))
        .background(Color(nsColor: .textBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private var title: String { board.asked != nil ? "よろしいですか" : board.status?.title ?? "様子を見ています" }
    private var scene: WindowStatus.Scene { board.asked != nil ? .ask : board.status?.scene ?? .wait }

    private var words: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(board.status?.now ?? "").font(.system(size: 16, weight: .bold))
            Text(board.status?.next ?? "").font(.system(size: 14)).foregroundStyle(.secondary)
        }
        .padding(EdgeInsets(top: 11, leading: 14, bottom: 0, trailing: 14))
    }

    private var lamps: some View {
        HStack {
            lamp("Claude", board.status?.claude)
            Spacer()
            lamp("サーバー", board.status?.server)
            Spacer()
            lamp("黒子", board.status?.kuroko)
        }
        .padding(.horizontal, 14)
    }

    /// 色が見分けにくくても分かるよう、形も変える
    private func lamp(_ name: String, _ lamp: WindowStatus.Lamp?) -> some View {
        HStack(spacing: 5) {
            switch lamp {
            case .good: Image(systemName: "circle.fill").foregroundStyle(.green)
            case .rest: Image(systemName: "circle").foregroundStyle(.orange)
            case .bad: Image(systemName: "xmark").foregroundStyle(.red)
            case nil: Image(systemName: "circle.dotted").foregroundStyle(.secondary)
            }
            Text(name)
        }
        .font(.system(size: 13, weight: .medium))
    }
}
