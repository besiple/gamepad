import SwiftUI

/// Selectable screen backgrounds (procedural, no image assets needed).
enum PadBackground: String, CaseIterable, Identifiable {
    case black
    case graphite
    case neon
    case midnight

    var id: String { rawValue }

    var title: String {
        switch self {
        case .black:    return "Чёрный"
        case .graphite: return "Графит"
        case .neon:     return "Неон"
        case .midnight: return "Полночь"
        }
    }
}

struct PadBackgroundView: View {
    let style: PadBackground

    var body: some View {
        GeometryReader { geo in
            let d = max(geo.size.width, geo.size.height)
            switch style {
            case .black:
                Color.black
            case .graphite:
                RadialGradient(colors: [PadTheme.bgCenter, PadTheme.bgEdge],
                               center: .center, startRadius: 0, endRadius: d * 0.72)
            case .neon:
                ZStack {
                    Color.black
                    RadialGradient(colors: [PadTheme.accent.opacity(0.26),
                                            PadTheme.accent.opacity(0.05),
                                            Color.clear],
                                   center: .topLeading, startRadius: 0, endRadius: d * 0.9)
                    RadialGradient(colors: [PadTheme.accent.opacity(0.13), Color.clear],
                                   center: .bottomTrailing, startRadius: 0, endRadius: d * 0.8)
                }
            case .midnight:
                ZStack {
                    LinearGradient(colors: [Color(red: 0.055, green: 0.085, blue: 0.20),
                                            Color(red: 0.012, green: 0.016, blue: 0.045)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    RadialGradient(colors: [Color(red: 0.32, green: 0.26, blue: 0.68).opacity(0.28),
                                            Color.clear],
                                   center: .topTrailing, startRadius: 0, endRadius: d * 0.72)
                }
            }
        }
    }
}
