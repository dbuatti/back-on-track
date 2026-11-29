import SwiftUI

/// The hard light edge on the top and left of a comic panel. The dark edge
/// comes from the ink offset behind the panel, so the two together read as a
/// printed, die-cut card rather than a soft app card.
struct TopLeftKeyline: Shape {
    var radius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + radius, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.minY))
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - radius))
        return path
    }
}

struct ComicPanel: ViewModifier {
    var face: Color
    var radius: CGFloat
    var inkX: CGFloat
    var inkY: CGFloat
    var keyline: CGFloat
    var stroke: CGFloat
    /// Settled panels sit flat: no offset shadow, an inset face.
    var settled: Bool
    /// Bare draws only the ink offset + stroke, no face fill. Used when the
    /// content supplies its own fill (e.g. the card is the progress bar).
    var bare: Bool
    /// Flat drops both the offset ink and the white keyline, leaving only a
    /// quiet outline. Used for panels inside a full-screen zone.
    var flat: Bool

    func body(content: Content) -> some View {
        content
            .background {
                GeometryReader { _ in
                    let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
                    ZStack {
                        if !settled && !flat {
                            shape.fill(BotComic.ink)
                                .offset(x: inkX, y: inkY)
                        }
                        if !bare {
                            shape.fill(face)
                        }
                        shape.stroke(BotComic.ink, lineWidth: flat ? 1.5 : stroke)
                        if !flat {
                            TopLeftKeyline(radius: radius)
                                .stroke(BotComic.keyline, lineWidth: keyline)
                                .padding(stroke / 2)
                        }
                    }
                    .allowsHitTesting(false)
                }
            }
    }
}

extension View {
    func comicPanel(
        face: Color = BotComic.paperHi,
        radius: CGFloat = 4,
        inkX: CGFloat = 5,
        inkY: CGFloat = 6,
        keyline: CGFloat = 3,
        stroke: CGFloat = 2.5,
        settled: Bool = false,
        bare: Bool = false,
        flat: Bool = false
    ) -> some View {
        modifier(ComicPanel(
            face: face,
            radius: radius,
            inkX: inkX,
            inkY: inkY,
            keyline: keyline,
            stroke: stroke,
            settled: settled,
            bare: bare,
            flat: flat
        ))
    }

    /// Keeps the ink offset from colliding with the next panel.
    func comicSpacing(_ amount: CGFloat = 7) -> some View {
        padding(.trailing, amount).padding(.bottom, amount)
    }
}

struct ComicPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(x: configuration.isPressed ? 3 : 0, y: configuration.isPressed ? 3 : 0)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

struct ComicButton: View {
    let title: String
    var systemImage: String?
    var face: Color
    var foreground: Color
    var action: () -> Void

    init(
        _ title: String,
        systemImage: String? = nil,
        face: Color = BotComic.paperHi,
        foreground: Color = BotComic.ink,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.face = face
        self.foreground = foreground
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage).font(.system(size: 14, weight: .semibold))
                }
                Text(title)
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
            }
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 46)
            .padding(.horizontal, 14)
            .background {
                let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
                ZStack {
                    shape.fill(BotComic.ink).offset(x: 3, y: 3)
                    shape.fill(face)
                    shape.stroke(BotComic.ink, lineWidth: 2)
                }
            }
            .padding(.trailing, 3)
            .padding(.bottom, 3)
        }
        .buttonStyle(ComicPressStyle())
    }
}

/// The small tracked caption that gives the compendium its comic voice.
struct ComicKicker: View {
    let text: String
    var color: Color = BotComic.inkSoft

    var body: some View {
        Text(text.uppercased())
            .font(BotComic.kickerFont)
            .tracking(1.6)
            .lineLimit(1)
            .minimumScaleFactor(0.62)
            .foregroundStyle(color)
    }
}
