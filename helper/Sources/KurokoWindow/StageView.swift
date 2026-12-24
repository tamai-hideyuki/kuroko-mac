import Domain
import SwiftUI

/// 金屏風の舞台。場面に合わせて黒子が演じる。
struct StageView: View {
    let title: String
    let scene: WindowStatus.Scene
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(
                colors: [Color(red: 0.94, green: 0.81, blue: 0.45), Color(red: 0.86, green: 0.66, blue: 0.24)],
                startPoint: .leading, endPoint: .trailing)
            Figure.color(.wood).frame(height: 16).frame(maxHeight: .infinity, alignment: .bottom)
            // 動くのは作業中だけ。ほかの時に描き直し続けて、電池を使わないようにする
            TimelineView(.animation(minimumInterval: 1 / 30, paused: scene != .work || still)) { time in
                Canvas { context, size in draw(in: context, size: size, at: time.date.timeIntervalSinceReferenceDate) }
            }
            Curtain(band: 34)
                .offset(x: scene == .stop ? 0 : -StatusView.width - 1)
                .animation(still ? nil : .easeInOut(duration: 0.7), value: scene == .stop)
            Text(title)
                .font(.custom("Hiragino Mincho ProN", size: 21))
                .foregroundStyle(Figure.color(.sumi))
                .padding(.horizontal, scene == .stop ? 8 : 0)
                .background(scene == .stop ? Figure.color(.paper) : .clear, in: RoundedRectangle(cornerRadius: 4))
                .padding(EdgeInsets(top: 10, leading: 14, bottom: 0, trailing: 14))
        }
        .clipped()
    }

    private func draw(in context: GraphicsContext, size: CGSize, at seconds: Double) {
        guard let figure else { return }
        let scale = (size.height - 8) / Figure.size.height
        var context = context
        context.translateBy(x: size.width - 12 - Figure.size.width * scale, y: 5)
        context.scaleBy(x: scale, y: scale)
        guard scene == .work, !still else { return figure.draw(in: context) }
        // 舞台の右半分を行き来する
        context.translateBy(x: -20 - 26 * cos(seconds * 2 * .pi / 4.8), y: 0)
        figure.draw(in: context, swing: 22 * sin(seconds * 2 * .pi / 0.6))
    }

    private var figure: Figure? {
        switch scene {
        case .wait: return .wait
        case .work: return .work
        case .ask: return .ask
        case .done: return .done
        case .cut: return .cut
        case .down: return .down
        case .stop: return nil
        }
    }
}

/// 定式幕の黒・柿・萌黄
struct Curtain: View {
    let band: CGFloat

    var body: some View {
        Canvas { context, size in
            let colors = [Figure.color(.sumi), Figure.color(.kaki), Color(red: 0.30, green: 0.42, blue: 0.18)]
            for i in 0..<Int((size.width / band).rounded(.up)) {
                let stripe = CGRect(x: CGFloat(i) * band, y: 0, width: band, height: size.height)
                context.fill(Path(stripe), with: .color(colors[i % 3]))
            }
        }
    }
}
