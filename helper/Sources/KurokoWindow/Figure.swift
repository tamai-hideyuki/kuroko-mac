import SwiftUI

/// 黒子の絵。座標は 120×116 の枠の中。
/// 線の書き方は、M 始点 / L 直線 / Q・C 曲線 / Z 閉じる / O 丸（中心と半径）。
struct Figure {
    enum Ink { case sumi, shade, veil, fold, line, skin, paper, kaki, wood }
    enum Part { case body, legA, legB }
    struct Piece {
        let d: String
        let ink: Ink
        /// 0 なら塗る
        var width: CGFloat = 0
        var part = Part.body
    }

    let pieces: [Piece]
    var headTurn: Double = 0
    var headShift = CGSize.zero

    static let size = CGSize(width: 120, height: 116)

    static let head = [
        Piece(d: "M 36 42 Q 34 8 60 8 Q 86 8 84 42 L 88 60 Q 60 70 32 60 Z", ink: .sumi),
        Piece(d: "M 43 27 Q 60 20 77 27 L 79 55 Q 60 62 41 55 Z", ink: .veil),
        Piece(d: "M 43 27 Q 60 20 77 27 L 77.5 31 Q 60 24 42.5 31 Z", ink: .fold),
        Piece(d: "M 50 38 Q 54 34 58 38 M 64 38 Q 68 34 72 38", ink: .skin, width: 2.6),
    ]

    static let wait = Figure(pieces: [
        Piece(d: "M 36 60 Q 60 52 84 60 L 92 100 Q 104 104 100 112 L 20 112 Q 16 104 28 100 Z", ink: .sumi),
        Piece(d: "M 34 100 Q 60 90 86 100", ink: .line, width: 3),
        Piece(d: "O 52 96 6 O 67 96 6", ink: .skin),
    ])

    static let work = Figure(pieces: [
        Piece(d: "M 58 78 L 42 108 L 30 108", ink: .sumi, width: 13, part: .legA),
        Piece(d: "M 58 78 L 76 106 L 86 106", ink: .shade, width: 13, part: .legB),
        Piece(d: "M 42 56 L 80 56 L 74 88 L 42 88 Z", ink: .sumi),
        Piece(d: "M 74 64 L 98 74", ink: .sumi, width: 12),
        Piece(d: "M 92 56 L 114 61 L 108 86 L 86 81 Z", ink: .paper),
        Piece(d: "M 96 63 L 108 66 M 94 70 L 106 73", ink: .kaki, width: 2.5),
        Piece(d: "O 97 78 6", ink: .skin),
    ], headTurn: 7)

    static let ask = Figure(pieces: [
        Piece(d: "M 38 60 L 82 60 L 94 104 L 94 112 L 26 112 L 26 104 Z", ink: .sumi),
        Piece(d: "M 80 68 L 100 56", ink: .sumi, width: 13),
        Piece(d: "M 102 60 L 102 34", ink: .wood, width: 4),
        Piece(d: "O 102 20 17", ink: .paper),
        Piece(d: "O 102 20 17", ink: .kaki, width: 4),
        Piece(d: "M 96 16 Q 96 9 102 9 Q 108 9 108 15 Q 108 19 102 22 L 102 24", ink: .sumi, width: 3.5),
        Piece(d: "O 102 30 2.2", ink: .sumi),
        Piece(d: "O 102 55 6", ink: .skin),
    ])

    static let done = Figure(pieces: [
        Piece(d: "M 50 72 Q 92 62 108 100 L 108 112 L 34 112 Z", ink: .sumi),
        Piece(d: "M 50 84 L 22 108", ink: .shade, width: 12),
        Piece(d: "O 19 109 6", ink: .skin),
    ], headTurn: -28, headShift: CGSize(width: -14, height: 34))

    static let cut = Figure(pieces: [
        Piece(d: "M 38 60 L 82 60 L 90 112 L 30 112 Z", ink: .sumi),
        Piece(d: "M 42 70 L 18 80 M 78 70 L 102 80", ink: .sumi, width: 12),
        Piece(d: "M 14 80 Q -14 96 -34 78 M 106 80 Q 116 92 108 110", ink: .kaki, width: 4),
        Piece(d: "M -42 70 L -49 63 M -44 82 L -53 85 M -38 62 L -39 53", ink: .sumi, width: 3),
        Piece(d: "O 16 80 6 O 104 80 6", ink: .skin),
    ])

    static let down = Figure(pieces: [
        Piece(d: "M 44 112 L 44 68 Q 66 58 88 74 Q 116 88 118 112 Z", ink: .sumi),
        Piece(d: "M 64 40 L 74 40 L 64 52 L 74 52 M 84 20 L 98 20 L 84 36 L 98 36", ink: .sumi, width: 3.5),
    ], headTurn: -82, headShift: CGSize(width: -6, height: 27))

    static func path(_ d: String) -> Path {
        var path = Path()
        var words = d.split(separator: " ")[...]
        func number() -> CGFloat { words.popFirst().flatMap { Double($0) }.map { CGFloat($0) } ?? 0 }
        func point() -> CGPoint {
            let x = number()
            return CGPoint(x: x, y: number())
        }
        while let command = words.popFirst() {
            switch command {
            case "M": path.move(to: point())
            case "L": path.addLine(to: point())
            case "Q":
                let control = point()
                path.addQuadCurve(to: point(), control: control)
            case "O":
                let center = point()
                let r = number()
                path.addEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
            case "Z": path.closeSubpath()
            default: return path
            }
        }
        return path
    }

    /// swing は脚の振り（度）
    func draw(in context: GraphicsContext, swing: Double = 0) {
        for piece in pieces {
            var part = context
            switch piece.part {
            case .body: break
            case .legA: Self.turn(&part, swing, around: CGPoint(x: 58, y: 78))
            case .legB: Self.turn(&part, -swing, around: CGPoint(x: 58, y: 78))
            }
            Self.draw(piece, in: part)
        }
        var top = context
        top.translateBy(x: headShift.width, y: headShift.height)
        Self.turn(&top, headTurn, around: CGPoint(x: 60, y: 60))
        for piece in Self.head { Self.draw(piece, in: top) }
    }

    private static func turn(_ context: inout GraphicsContext, _ degrees: Double, around center: CGPoint) {
        context.translateBy(x: center.x, y: center.y)
        context.rotate(by: .degrees(degrees))
        context.translateBy(x: -center.x, y: -center.y)
    }

    private static func draw(_ piece: Piece, in context: GraphicsContext) {
        let shading = GraphicsContext.Shading.color(color(piece.ink))
        if piece.width == 0 {
            context.fill(path(piece.d), with: shading)
        } else {
            context.stroke(path(piece.d), with: shading, style: StrokeStyle(lineWidth: piece.width, lineCap: .round, lineJoin: .round))
        }
    }

    static func color(_ ink: Ink) -> Color {
        switch ink {
        case .sumi: return rgb(0x171412)
        case .shade: return rgb(0x2B2521)
        case .veil: return rgb(0x39322D)
        case .fold: return rgb(0x5A4F47)
        case .line: return rgb(0x453C35)
        case .skin: return rgb(0xF0CFA4)
        case .paper: return rgb(0xFFFDF7)
        case .kaki: return rgb(0xC4501B)
        case .wood: return rgb(0x8A5426)
        }
    }

    private static func rgb(_ hex: Int) -> Color {
        Color(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}
