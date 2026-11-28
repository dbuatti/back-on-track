import SwiftUI
import UIKit

private func dyn(_ light: UIColor, _ dark: UIColor) -> Color {
    Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? dark : light
    })
}

enum BotTheme {
    static let cream = dyn(UIColor(red: 0.969, green: 0.937, blue: 0.886, alpha: 1),
                           UIColor(red: 0.125, green: 0.106, blue: 0.094, alpha: 1))
    static let card = dyn(UIColor(red: 1.0, green: 0.984, blue: 0.953, alpha: 1),
                          UIColor(red: 0.165, green: 0.141, blue: 0.125, alpha: 1))
    static let field = dyn(UIColor(red: 1.0, green: 1.0, blue: 0.976, alpha: 1),
                           UIColor(red: 0.200, green: 0.173, blue: 0.153, alpha: 1))
    static let ink = dyn(UIColor(red: 0.227, green: 0.184, blue: 0.157, alpha: 1),
                         UIColor(red: 0.957, green: 0.925, blue: 0.886, alpha: 1))
    static let soft = dyn(UIColor(red: 0.416, green: 0.353, blue: 0.290, alpha: 1),
                          UIColor(red: 0.800, green: 0.737, blue: 0.671, alpha: 1))
    static let line = dyn(UIColor(red: 0.910, green: 0.851, blue: 0.784, alpha: 1),
                          UIColor(red: 0.275, green: 0.231, blue: 0.204, alpha: 1))
    static let accent = dyn(UIColor(red: 0.788, green: 0.416, blue: 0.290, alpha: 1),
                            UIColor(red: 0.910, green: 0.627, blue: 0.498, alpha: 1))
    static let accentDeep = dyn(UIColor(red: 0.604, green: 0.290, blue: 0.188, alpha: 1),
                                UIColor(red: 0.949, green: 0.753, blue: 0.659, alpha: 1))
    static let accentSoft = dyn(UIColor(red: 0.949, green: 0.878, blue: 0.847, alpha: 1),
                                UIColor(red: 0.275, green: 0.192, blue: 0.153, alpha: 1))
    static let sun = dyn(UIColor(red: 0.878, green: 0.659, blue: 0.353, alpha: 1),
                         UIColor(red: 0.847, green: 0.643, blue: 0.416, alpha: 1))
    static let sunSoft = dyn(UIColor(red: 0.965, green: 0.902, blue: 0.784, alpha: 1),
                             UIColor(red: 0.275, green: 0.200, blue: 0.149, alpha: 1))
    static let evening = dyn(UIColor(red: 0.604, green: 0.498, blue: 0.690, alpha: 1),
                             UIColor(red: 0.710, green: 0.655, blue: 0.816, alpha: 1))
    static let eveningSoft = dyn(UIColor(red: 0.925, green: 0.894, blue: 0.949, alpha: 1),
                                 UIColor(red: 0.220, green: 0.184, blue: 0.271, alpha: 1))
    static let sage = dyn(UIColor(red: 0.435, green: 0.561, blue: 0.463, alpha: 1),
                          UIColor(red: 0.561, green: 0.682, blue: 0.588, alpha: 1))
    static let sageSoft = dyn(UIColor(red: 0.878, green: 0.914, blue: 0.863, alpha: 1),
                              UIColor(red: 0.188, green: 0.247, blue: 0.204, alpha: 1))

    static let backgroundTop = dyn(UIColor(red: 0.985, green: 0.963, blue: 0.925, alpha: 1),
                                   UIColor(red: 0.141, green: 0.114, blue: 0.102, alpha: 1))
    static let backgroundBottom = dyn(UIColor(red: 0.953, green: 0.910, blue: 0.875, alpha: 1),
                                      UIColor(red: 0.098, green: 0.082, blue: 0.098, alpha: 1))

    static let titleFont = Font.system(.largeTitle, design: .rounded).weight(.bold)
    static let headingFont = Font.system(.headline, design: .rounded).weight(.semibold)

    static func ui(_ light: UIColor, _ dark: UIColor) -> UIColor {
        UIColor { traits in traits.userInterfaceStyle == .dark ? dark : light }
    }

    static var backgroundGradient: LinearGradient {
        LinearGradient(colors: [backgroundTop, cream, backgroundBottom], startPoint: .top, endPoint: .bottom)
    }

    static var accentGradient: LinearGradient {
        LinearGradient(colors: [accent, accentDeep], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var eveningGradient: LinearGradient {
        LinearGradient(colors: [eveningSoft, evening.opacity(0.35)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static func phaseTint(for date: Date) -> Color {
        let hour = Calendar.current.component(.hour, from: date)
        switch hour {
        case 5..<12: return sun
        case 12..<17: return sage
        case 17..<22: return evening
        default: return accent
        }
    }

    static func phaseGradient(for date: Date) -> LinearGradient {
        let tint = phaseTint(for: date)
        return LinearGradient(
            colors: [tint.opacity(0.16), cream, tint.opacity(0.10)],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

// MARK: - Comic day compendium
//
// Printed-comic tokens: warm paper, warm-brown ink (never black), flat panels
// with a hard ink offset on the bottom/right and a thin white keyline on the
// top/left. Every colour stays below 0.42 saturation so the day reads calm.

struct ZonePalette {
    let face: Color
    let deep: Color
    let soft: Color
}

enum BotComic {
    static let paper = dyn(UIColor(red: 0.961, green: 0.925, blue: 0.867, alpha: 1),
                           UIColor(red: 0.114, green: 0.094, blue: 0.110, alpha: 1))
    static let paperHi = dyn(UIColor(red: 0.984, green: 0.961, blue: 0.914, alpha: 1),
                             UIColor(red: 0.157, green: 0.129, blue: 0.153, alpha: 1))
    static let paperLo = dyn(UIColor(red: 0.910, green: 0.863, blue: 0.784, alpha: 1),
                             UIColor(red: 0.078, green: 0.063, blue: 0.082, alpha: 1))
    static let ink = dyn(UIColor(red: 0.188, green: 0.145, blue: 0.122, alpha: 1),
                         UIColor(red: 0.965, green: 0.922, blue: 0.867, alpha: 1))
    static let inkSoft = dyn(UIColor(red: 0.420, green: 0.345, blue: 0.282, alpha: 1),
                             UIColor(red: 0.765, green: 0.686, blue: 0.616, alpha: 1))
    static let inkFaint = dyn(UIColor(red: 0.631, green: 0.549, blue: 0.463, alpha: 1),
                              UIColor(red: 0.549, green: 0.478, blue: 0.420, alpha: 1))
    static let rule = dyn(UIColor(red: 0.851, green: 0.776, blue: 0.675, alpha: 1),
                          UIColor(red: 0.227, green: 0.188, blue: 0.220, alpha: 1))
    /// Text that sits on an ink-filled button.
    static let highlight = dyn(UIColor(red: 1.000, green: 0.969, blue: 0.902, alpha: 1),
                               UIColor(red: 0.965, green: 0.922, blue: 0.867, alpha: 1))

    /// The thin bright edge on the top and left of a panel.
    static let keyline = dyn(UIColor(white: 1, alpha: 0.92),
                             UIColor(white: 1, alpha: 0.42))

    static let greetingFont = Font.system(.largeTitle, design: .serif)
    static let kickerFont = Font.system(size: 11, weight: .bold)
    static let cardTitleFont = Font.system(.headline, design: .rounded).weight(.semibold)
    static let bodyFont = Font.system(.body, design: .rounded)

    static func zone(_ kind: CardKind) -> ZonePalette {
        switch kind {
        case .morning:
            return ZonePalette(
                face: dyn(UIColor(red: 0.902, green: 0.722, blue: 0.361, alpha: 1),
                          UIColor(red: 0.478, green: 0.353, blue: 0.180, alpha: 1)),
                deep: dyn(UIColor(red: 0.604, green: 0.459, blue: 0.161, alpha: 1),
                          UIColor(red: 0.290, green: 0.208, blue: 0.102, alpha: 1)),
                soft: dyn(UIColor(red: 0.965, green: 0.890, blue: 0.722, alpha: 1),
                          UIColor(red: 0.235, green: 0.180, blue: 0.110, alpha: 1))
            )
        case .anchors:
            return ZonePalette(
                face: dyn(UIColor(red: 0.616, green: 0.711, blue: 0.604, alpha: 1),
                          UIColor(red: 0.271, green: 0.376, blue: 0.286, alpha: 1)),
                deep: dyn(UIColor(red: 0.329, green: 0.455, blue: 0.353, alpha: 1),
                          UIColor(red: 0.157, green: 0.231, blue: 0.180, alpha: 1)),
                soft: dyn(UIColor(red: 0.863, green: 0.906, blue: 0.851, alpha: 1),
                          UIColor(red: 0.180, green: 0.239, blue: 0.196, alpha: 1))
            )
        case .focus:
            return ZonePalette(
                face: dyn(UIColor(red: 0.706, green: 0.604, blue: 0.796, alpha: 1),
                          UIColor(red: 0.361, green: 0.282, blue: 0.502, alpha: 1)),
                deep: dyn(UIColor(red: 0.431, green: 0.329, blue: 0.541, alpha: 1),
                          UIColor(red: 0.208, green: 0.161, blue: 0.310, alpha: 1)),
                soft: dyn(UIColor(red: 0.902, green: 0.867, blue: 0.941, alpha: 1),
                          UIColor(red: 0.220, green: 0.184, blue: 0.271, alpha: 1))
            )
        case .communications:
            return ZonePalette(
                face: dyn(UIColor(red: 0.875, green: 0.663, blue: 0.635, alpha: 1),
                          UIColor(red: 0.541, green: 0.345, blue: 0.345, alpha: 1)),
                deep: dyn(UIColor(red: 0.604, green: 0.388, blue: 0.369, alpha: 1),
                          UIColor(red: 0.333, green: 0.200, blue: 0.200, alpha: 1)),
                soft: dyn(UIColor(red: 0.957, green: 0.871, blue: 0.855, alpha: 1),
                          UIColor(red: 0.259, green: 0.180, blue: 0.180, alpha: 1))
            )
        case .study:
            return ZonePalette(
                face: dyn(UIColor(red: 0.624, green: 0.690, blue: 0.769, alpha: 1),
                          UIColor(red: 0.290, green: 0.353, blue: 0.431, alpha: 1)),
                deep: dyn(UIColor(red: 0.353, green: 0.431, blue: 0.525, alpha: 1),
                          UIColor(red: 0.165, green: 0.204, blue: 0.251, alpha: 1)),
                soft: dyn(UIColor(red: 0.871, green: 0.902, blue: 0.933, alpha: 1),
                          UIColor(red: 0.180, green: 0.216, blue: 0.259, alpha: 1))
            )
        case .recreation:
            return ZonePalette(
                face: dyn(UIColor(red: 0.886, green: 0.690, blue: 0.541, alpha: 1),
                          UIColor(red: 0.478, green: 0.333, blue: 0.224, alpha: 1)),
                deep: dyn(UIColor(red: 0.635, green: 0.439, blue: 0.290, alpha: 1),
                          UIColor(red: 0.275, green: 0.188, blue: 0.122, alpha: 1)),
                soft: dyn(UIColor(red: 0.965, green: 0.886, blue: 0.824, alpha: 1),
                          UIColor(red: 0.235, green: 0.176, blue: 0.125, alpha: 1))
            )
        case .housework:
            return ZonePalette(
                face: dyn(UIColor(red: 0.612, green: 0.749, blue: 0.682, alpha: 1),
                          UIColor(red: 0.247, green: 0.361, blue: 0.314, alpha: 1)),
                deep: dyn(UIColor(red: 0.333, green: 0.475, blue: 0.420, alpha: 1),
                          UIColor(red: 0.141, green: 0.208, blue: 0.176, alpha: 1)),
                soft: dyn(UIColor(red: 0.863, green: 0.922, blue: 0.890, alpha: 1),
                          UIColor(red: 0.165, green: 0.220, blue: 0.196, alpha: 1))
            )
        case .freeTime:
            return ZonePalette(
                face: dyn(UIColor(red: 0.776, green: 0.663, blue: 0.776, alpha: 1),
                          UIColor(red: 0.416, green: 0.310, blue: 0.439, alpha: 1)),
                deep: dyn(UIColor(red: 0.522, green: 0.396, blue: 0.541, alpha: 1),
                          UIColor(red: 0.231, green: 0.173, blue: 0.251, alpha: 1)),
                soft: dyn(UIColor(red: 0.929, green: 0.878, blue: 0.933, alpha: 1),
                          UIColor(red: 0.212, green: 0.176, blue: 0.227, alpha: 1))
            )
        }
    }

    /// Grey, but still readable. Used when a zone is complete.
    static let settled = dyn(UIColor(red: 0.706, green: 0.675, blue: 0.639, alpha: 1),
                             UIColor(red: 0.290, green: 0.271, blue: 0.259, alpha: 1))
}

struct BotCard: ViewModifier {    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    func body(content: Content) -> some View {
        content
            .opacity(reduceMotion ? 1 : (appeared ? 1 : 0))
            .offset(y: reduceMotion ? 0 : (appeared ? 0 : 8))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeOut(duration: 0.35)) { appeared = true }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BotTheme.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(BotTheme.line.opacity(0.45), lineWidth: 1)
            )
            .shadow(color: BotTheme.ink.opacity(0.06), radius: 14, x: 0, y: 7)
    }
}

struct BotSectionHeader: View {
    let title: String
    let systemImage: String
    var tint: Color = BotTheme.accent

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 28, height: 28)
                .background(tint.opacity(0.12), in: Circle())
            Text(title)
                .font(BotTheme.headingFont)
                .foregroundStyle(BotTheme.ink)
        }
    }
}

extension View {
    func botCard() -> some View { modifier(BotCard()) }

    func botBackground() -> some View {
        TimelineView(.periodic(from: .now, by: 300)) { context in
            ZStack {
                BotTheme.phaseGradient(for: context.date).ignoresSafeArea()
                self
            }
            .tint(BotTheme.accent)
        }
    }
}
