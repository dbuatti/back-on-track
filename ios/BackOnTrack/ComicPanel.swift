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
    var texture: PanelTexture = .none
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
                            if texture != .none {
                                PanelTextureFill(texture: texture)
                                    .clipShape(shape)
                                    .allowsHitTesting(false)
                            }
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
    /// A panel whose ink offset, stroke, keyline, and corner radius default to
    /// the current art direction. Pass explicit values to override a single
    /// panel without losing the style's other characteristics.
    func comicPanel(
        face: Color = BotComic.paperHi,
        radius: CGFloat? = nil,
        inkX: CGFloat? = nil,
        inkY: CGFloat? = nil,
        keyline: CGFloat? = nil,
        stroke: CGFloat? = nil,
        settled: Bool = false,
        bare: Bool = false,
        flat: Bool = false,
        style: ComicArtStyle = .current
    ) -> some View {
        let look = style.panelStyle
        return modifier(ComicPanel(
            face: face,
            radius: radius ?? look.radius,
            inkX: inkX ?? look.inkX,
            inkY: inkY ?? look.inkY,
            keyline: keyline ?? look.keyline,
            stroke: stroke ?? look.stroke,
            texture: look.texture,
            settled: settled,
            bare: bare,
            flat: flat
        ))
    }

    /// Keeps the ink offset from colliding with the next panel. Without an
    /// explicit amount, leaves room for the current art direction's offset.
    func comicSpacing(_ amount: CGFloat? = nil) -> some View {
        let gap = amount ?? max(ComicArtStyle.current.panelStyle.inkX,
                                ComicArtStyle.current.panelStyle.inkY) + 1
        return padding(.trailing, gap).padding(.bottom, gap)
    }
}

/// A very quiet printed texture that sits on the panel face. Kept low-contrast
/// so it reads as paper grain, not decoration.
struct PanelTextureFill: View {
    let texture: PanelTexture

    var body: some View {
        Canvas { context, size in
            let ink = BotComic.ink
            switch texture {
            case .none:
                break
            case .halftone:
                let spacing: CGFloat = 8
                var y: CGFloat = spacing / 2
                while y < size.height {
                    var x: CGFloat = spacing / 2
                    while x < size.width {
                        let dot = CGRect(x: x - 0.9, y: y - 0.9, width: 1.8, height: 1.8)
                        context.fill(Path(ellipseIn: dot), with: .color(ink.opacity(0.09)))
                        x += spacing
                    }
                    y += spacing
                }
            case .hatch:
                var path = Path()
                let spacing: CGFloat = 10
                var x = -size.height
                while x < size.width {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x + size.height, y: size.height))
                    x += spacing
                }
                context.stroke(path, with: .color(ink.opacity(0.07)), lineWidth: 1)
            case .grid:
                var path = Path()
                let spacing: CGFloat = 10
                var x: CGFloat = spacing
                while x < size.width {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                    x += spacing
                }
                var y: CGFloat = spacing
                while y < size.height {
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y))
                    y += spacing
                }
                context.stroke(path, with: .color(ink.opacity(0.06)), lineWidth: 0.8)
            }
        }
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
