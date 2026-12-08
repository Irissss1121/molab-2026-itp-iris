import SwiftUI

// The same face, outline and color follow a memory from the editor to its map pin.
enum StickerStyle {
    case sun, lilac, sky, coral, silver

    init(_ symbol: String?) {
        switch symbol {
        case "😊", "😄", "🤩": self = .sun
        case "🥹", "😌", "😴": self = .lilac
        case "🤔", "😢": self = .sky
        case "😣": self = .coral
        default: self = .silver
        }
    }

    var color: Color {
        switch self {
        case .sun: Color(red: 1.00, green: 0.71, blue: 0.50)
        case .lilac: Color(red: 0.80, green: 0.73, blue: 0.98)
        case .sky: Color(red: 0.66, green: 0.79, blue: 1.00)
        case .coral: Color(red: 1.00, green: 0.71, blue: 0.73)
        case .silver: Color(red: 0.87, green: 0.88, blue: 0.91)
        }
    }

    var lobes: Int {
        switch self {
        case .sun: 10
        case .sky, .silver: 4
        case .lilac, .coral: 5
        }
    }
}

private struct StickerOutline: Shape {
    let lobes: Int

    func path(in rect: CGRect) -> Path {
        // A gently varying radius makes the rounded edge of the sticker.
        var path = Path()
        for step in 0..<100 {
            let angle = Double(step) * 2 * .pi / 100
            let radius = 0.46 + 0.035 * cos(Double(lobes) * angle)
            let point = CGPoint(x: rect.midX + rect.width * radius * cos(angle),
                                y: rect.midY + rect.height * radius * sin(angle))
            if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

struct MoodSticker: View {
    let symbol: String
    var label: String? = nil
    var size: CGFloat = 42

    var body: some View {
        let style = StickerStyle(symbol)
        VStack(spacing: 1) {
            Text(symbol).font(.system(size: size * (label == nil ? 0.56 : 0.40)))
            if let label, label != symbol {
                Text(label).font(.system(size: min(12, size * 0.15), weight: .bold))
                    .foregroundStyle(.black).lineLimit(1).padding(.horizontal, size * 0.13)
            }
        }
        .frame(width: size, height: size * 0.96)
        .background(style.color, in: StickerOutline(lobes: style.lobes))
        .rotationEffect(.degrees(style == .sun ? -7 : 6))
        .accessibilityHidden(true)
    }
}
