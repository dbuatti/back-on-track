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
//
// Art directions share one layout and one night-flip machine. Each style
// changes both its zone palette and the panel's printed personality (ink
// offset, stroke weight, keyline, and corner radius), so the choice reads as
// a real art direction rather than a colour filter. Riso is the default;
// every other style is selectable in Settings.

/// An illustration direction. Colour and panel geometry move together; card
/// order, controls and the 6pm wind-down never move.
enum ComicArtStyle: String, Codable, CaseIterable, Identifiable {
    // Set 1 — art packs
    case riso
    case plush
    case city
    // Set 2 — linework registers
    case supplement
    case dominoes
    case almanac

    var id: String { rawValue }

    /// Visual personality for comic panels. Each style gets its own ink offset,
    /// stroke weight, corner radius, and keyline feel.
    var panelStyle: PanelStyle {
        switch self {
        case .riso: return PanelStyle(inkX: 4, inkY: 5, stroke: 2.5, keyline: 3, radius: 4, texture: .none)
        case .city: return PanelStyle(inkX: 5, inkY: 7, stroke: 3, keyline: 2, radius: 6, texture: .halftone)
        case .plush: return PanelStyle(inkX: 3, inkY: 4, stroke: 2, keyline: 4, radius: 8, texture: .none)
        case .supplement: return PanelStyle(inkX: 6, inkY: 8, stroke: 2, keyline: 2, radius: 2, texture: .hatch)
        case .dominoes: return PanelStyle(inkX: 4, inkY: 5, stroke: 3.5, keyline: 2.5, radius: 3, texture: .none)
        case .almanac: return PanelStyle(inkX: 5, inkY: 7, stroke: 1.5, keyline: 4.5, radius: 2, texture: .grid)
        }
    }

    /// Set this style belongs to, for the Settings section heading.
    var family: String {
        switch self {
        case .riso, .plush, .city: return "Art packs"
        case .supplement, .dominoes, .almanac: return "Linework"
        }
    }

    var label: String {
        switch self {
        case .riso: return "Riso sunrise"
        case .city: return "Paper city"
        case .plush: return "Plush storybook"
        case .supplement: return "Sunday supplement"
        case .dominoes: return "Gouache dominoes"
        case .almanac: return "Blueprint almanac"
        }
    }

    var note: String {
        switch self {
        case .riso: return "Two-colour print. Warm, clean edges, no grain."
        case .city: return "Deeper purples with a soft halftone grain."
        case .plush: return "Softer pinks, rounder corners, quiet and cloth-like."
        case .supplement: return "Broadsheet engraving with a fine diagonal hatch."
        case .dominoes: return "Flat gouache. A bold ink line and no grain."
        case .almanac: return "Blueprint field notes with a quiet graph grid."
        }
    }

    /// The chosen style is kept in UserDefaults directly, so it survives even
    /// before a state save and is not overwritten by an older sync pull.
    static let storeKey = "bot.comicArtStyle"
    static var current: ComicArtStyle {
        get {
            guard let raw = UserDefaults.standard.string(forKey: storeKey),
                  let style = ComicArtStyle(rawValue: raw) else { return .riso }
            return style
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: storeKey)
        }
    }

    /// Each family keeps its own remembered choice. `current` remains the
    /// single style actually applied to the UI.
    static func key(for family: String) -> String {
        family == "Linework" ? "bot.comicLinework" : "bot.comicArtPack"
    }

    static func selected(for family: String) -> ComicArtStyle {
        let defaults = UserDefaults.standard
        if let raw = defaults.string(forKey: key(for: family)),
           let style = ComicArtStyle(rawValue: raw), style.family == family {
            return style
        }
        return family == "Linework" ? .supplement : .riso
    }

    static func select(_ style: ComicArtStyle) {
        UserDefaults.standard.set(style.rawValue, forKey: key(for: style.family))
        current = style
    }
}

/// A very quiet printed texture. Kept subtle so the day stays calm.
enum PanelTexture {
    case none
    case halftone
    case hatch
    case grid
}

/// Visual personality for a comic panel. Carried by each art style.
struct PanelStyle {
    var inkX: CGFloat
    var inkY: CGFloat
    var stroke: CGFloat
    var keyline: CGFloat
    var radius: CGFloat
    var texture: PanelTexture = .none
}


/// A zone's three tones. Stored as adaptive Colours; the style variants are
/// built from explicit component triples so no iOS 17 colour APIs are needed.
struct ZonePalette {
    let face: Color
    let deep: Color
    let soft: Color
}

/// Raw RGB components (0...1) for one tone in light and dark.
private struct Tone {
    let light: (CGFloat, CGFloat, CGFloat)
    let dark: (CGFloat, CGFloat, CGFloat)

    func color() -> Color {
        dyn(
            UIColor(red: light.0, green: light.1, blue: light.2, alpha: 1),
            UIColor(red: dark.0, green: dark.1, blue: dark.2, alpha: 1)
        )
    }

    /// Blend toward another tone by `fraction`, component-wise.
    func blended(_ other: Tone, _ fraction: CGFloat) -> Tone {
        func mix(_ a: (CGFloat, CGFloat, CGFloat), _ b: (CGFloat, CGFloat, CGFloat)) -> (CGFloat, CGFloat, CGFloat) {
            (a.0 + (b.0 - a.0) * fraction,
             a.1 + (b.1 - a.1) * fraction,
             a.2 + (b.2 - a.2) * fraction)
        }
        return Tone(light: mix(light, other.light), dark: mix(dark, other.dark))
    }
}

private let duskTone = Tone(
    light: (0.604, 0.498, 0.690),
    dark: (0.710, 0.655, 0.816)
)
private let roseTone = Tone(
    light: (0.918, 0.741, 0.752),
    dark: (0.325, 0.239, 0.271)
)
private let paperTone = Tone(
    light: (0.961, 0.925, 0.867),
    dark: (0.114, 0.094, 0.110)
)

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

    /// A muted rose used by the plush direction's soft tones.
    static let plushPink = dyn(UIColor(red: 0.918, green: 0.741, blue: 0.752, alpha: 1),
                               UIColor(red: 0.325, green: 0.239, blue: 0.271, alpha: 1))

    static let greetingFont = Font.system(.largeTitle, design: .serif)
    static let kickerFont = Font.system(size: 11, weight: .bold)
    static let cardTitleFont = Font.system(.headline, design: .rounded).weight(.semibold)
    static let bodyFont = Font.system(.body, design: .rounded)

    /// The canonical riso tones for every zone kind, as raw components. This
    /// is the single source of truth; each art style applies a small transform
    /// to these tones, so a new style costs a few lines, not a new palette set.
    private static func tones(_ kind: CardKind) -> (Tone, Tone, Tone) {
        switch kind {
        case .morning:
            return (Tone(light:(0.902,0.722,0.361), dark:(0.478,0.353,0.180)),
                    Tone(light:(0.604,0.459,0.161), dark:(0.290,0.208,0.102)),
                    Tone(light:(0.965,0.890,0.722), dark:(0.235,0.180,0.110)))
        case .anchors:
            return (Tone(light:(0.616,0.711,0.604), dark:(0.271,0.376,0.286)),
                    Tone(light:(0.329,0.455,0.353), dark:(0.157,0.231,0.180)),
                    Tone(light:(0.863,0.906,0.851), dark:(0.180,0.239,0.196)))
        case .focus:
            return (Tone(light:(0.706,0.604,0.796), dark:(0.361,0.282,0.502)),
                    Tone(light:(0.431,0.329,0.541), dark:(0.208,0.161,0.310)),
                    Tone(light:(0.902,0.867,0.941), dark:(0.220,0.184,0.271)))
        case .communications:
            return (Tone(light:(0.875,0.663,0.635), dark:(0.541,0.345,0.345)),
                    Tone(light:(0.604,0.388,0.369), dark:(0.333,0.200,0.200)),
                    Tone(light:(0.957,0.871,0.855), dark:(0.259,0.180,0.180)))
        case .addiction:
            // Deep terracotta — clearly warmer and redder than communications.
            return (Tone(light:(0.831,0.416,0.353), dark:(0.478,0.208,0.169)),
                    Tone(light:(0.573,0.243,0.196), dark:(0.290,0.122,0.098)),
                    Tone(light:(0.957,0.855,0.827), dark:(0.235,0.137,0.114)))
        case .study:
            // Strong slate blue — distinct from housework's green.
            return (Tone(light:(0.478,0.573,0.776), dark:(0.235,0.290,0.451)),
                    Tone(light:(0.278,0.353,0.545), dark:(0.133,0.173,0.286)),
                    Tone(light:(0.847,0.886,0.949), dark:(0.165,0.196,0.286)))
        case .recreation:
            // Bright ochre — warmer and more golden than morning's mustard.
            return (Tone(light:(0.929,0.706,0.353), dark:(0.478,0.333,0.145)),
                    Tone(light:(0.678,0.463,0.196), dark:(0.275,0.176,0.078)),
                    Tone(light:(0.976,0.910,0.792), dark:(0.235,0.165,0.094)))
        case .housework:
            // Fresh teal-green — cooler and greener than anchors' sage.
            return (Tone(light:(0.416,0.749,0.663), dark:(0.180,0.361,0.310)),
                    Tone(light:(0.235,0.475,0.412), dark:(0.110,0.208,0.180)),
                    Tone(light:(0.824,0.933,0.898), dark:(0.145,0.220,0.196)))
        case .freeTime:
            return (Tone(light:(0.776,0.663,0.776), dark:(0.416,0.310,0.439)),
                    Tone(light:(0.522,0.396,0.541), dark:(0.231,0.173,0.251)),
                    Tone(light:(0.929,0.878,0.933), dark:(0.212,0.176,0.227)))
        }
    }

    /// Build a zone palette for the selected art direction. The panel itself
    /// also changes shape through `ComicArtStyle.panelStyle`; card order,
    /// controls and the 6pm flip stay identical.
    static func zone(_ kind: CardKind, style: ComicArtStyle = .current) -> ZonePalette {
        let (face, deep, soft) = tones(kind)
        switch style {
        case .riso:
            return ZonePalette(face: face.color(), deep: deep.color(), soft: soft.color())
        case .city:
            // Dusk: sink the faces a little, cool the soft tones toward purple.
            return ZonePalette(
                face: face.blended(duskTone, 0.18).color(),
                deep: deep.color(),
                soft: soft.blended(duskTone, 0.24).color()
            )
        case .plush:
            // Cloth book: lift faces toward their soft tone and warm soft toward rose.
            return ZonePalette(
                face: face.blended(soft, 0.38).color(),
                deep: deep.color(),
                soft: soft.blended(roseTone, 0.22).color()
            )
        case .supplement:
            // Broadsheet: newsprint faces, ink offset carried by the deep tone.
            return ZonePalette(
                face: face.blended(paperTone, 0.24).color(),
                deep: deep.color(),
                soft: soft.blended(paperTone, 0.12).color()
            )
        case .dominoes:
            // Dominoes: richer faces, one flat contour; still below 0.42 sat.
            return ZonePalette(
                face: face.blended(deep, 0.12).color(),
                deep: deep.color(),
                soft: soft.color()
            )
        case .almanac:
            // Almanac: cool field-note faces, pencil-pink annotations.
            return ZonePalette(
                face: face.blended(paperTone, 0.34).color(),
                deep: deep.blended(duskTone, 0.20).color(),
                soft: soft.blended(roseTone, 0.16).color()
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
