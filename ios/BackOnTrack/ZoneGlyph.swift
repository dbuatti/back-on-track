import SwiftUI

/// Small ink-drawn vignettes, one per zone, built from SwiftUI shapes with a
/// warm ink outline. Calm and static — no animation. Decorative only: the
/// zone name is always real text beside it.
struct ZoneGlyph: View {
    let kind: CardKind
    var size: CGFloat = 22
    var color: Color = BotComic.ink

    var body: some View {
        Canvas { context, canvasSize in
            let s = min(canvasSize.width, canvasSize.height)
            let rect = CGRect(origin: .zero, size: canvasSize)
            let ink = GraphicsContext.Shading.color(color.opacity(0.85))
            switch kind {
            case .morning: drawSun(in: rect, context: &context, ink: ink, s: s)
            case .anchors: drawLeaf(in: rect, context: &context, ink: ink, s: s)
            case .focus: drawDisc(in: rect, context: &context, ink: ink, s: s)
            case .communications: drawChat(in: rect, context: &context, ink: ink, s: s)
            case .addiction: drawHourglass(in: rect, context: &context, ink: ink, s: s)
            case .study: drawBook(in: rect, context: &context, ink: ink, s: s)
            case .recreation: drawPinwheel(in: rect, context: &context, ink: ink, s: s)
            case .housework: drawBroom(in: rect, context: &context, ink: ink, s: s)
            case .freeTime: drawCloud(in: rect, context: &context, ink: ink, s: s)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func drawSun(in rect: CGRect, context: inout GraphicsContext, ink: GraphicsContext.Shading, s: CGFloat) {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = s * 0.26
        context.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: ink)
        for i in 0..<5 {
            let angle = (CGFloat(i) / 5) * 2 * .pi - .pi / 2
            let inner = CGPoint(x: c.x + cos(angle) * r * 1.5, y: c.y + sin(angle) * r * 1.5)
            let outer = CGPoint(x: c.x + cos(angle) * r * 2.1, y: c.y + sin(angle) * r * 2.1)
            var ray = Path()
            ray.move(to: inner)
            ray.addLine(to: outer)
            context.stroke(ray, with: ink, lineWidth: 2)
        }
    }

    private func drawLeaf(in rect: CGRect, context: inout GraphicsContext, ink: GraphicsContext.Shading, s: CGFloat) {
        var leaf = Path()
        leaf.move(to: CGPoint(x: rect.minX + s * 0.2, y: rect.maxY - s * 0.2))
        leaf.addCurve(to: CGPoint(x: rect.maxX - s * 0.2, y: rect.minY + s * 0.2),
                      control1: CGPoint(x: rect.minX + s * 0.2, y: rect.minY + s * 0.2),
                      control2: CGPoint(x: rect.maxX - s * 0.2, y: rect.maxY - s * 0.2))
        leaf.addCurve(to: CGPoint(x: rect.minX + s * 0.2, y: rect.maxY - s * 0.2),
                      control1: CGPoint(x: rect.maxX - s * 0.2, y: rect.maxY - s * 0.2),
                      control2: CGPoint(x: rect.minX + s * 0.2, y: rect.minY + s * 0.2))
        context.stroke(leaf, with: ink, lineWidth: 2)
        var midrib = Path()
        midrib.move(to: CGPoint(x: rect.minX + s * 0.2, y: rect.maxY - s * 0.2))
        midrib.addLine(to: CGPoint(x: rect.maxX - s * 0.2, y: rect.minY + s * 0.2))
        context.stroke(midrib, with: ink, lineWidth: 1.5)
    }

    private func drawDisc(in rect: CGRect, context: inout GraphicsContext, ink: GraphicsContext.Shading, s: CGFloat) {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = s * 0.32
        let full = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
        context.stroke(Path(ellipseIn: full), with: ink, lineWidth: 2)
        var wedge = Path()
        wedge.move(to: c)
        wedge.addArc(center: c, radius: r * 0.72, startAngle: .degrees(-40), endAngle: .degrees(80), clockwise: false)
        wedge.addLine(to: c)
        context.fill(wedge, with: ink)
    }

    private func drawChat(in rect: CGRect, context: inout GraphicsContext, ink: GraphicsContext.Shading, s: CGFloat) {
        var tail1 = Path()
        let r1 = CGRect(x: rect.minX + s * 0.08, y: rect.minY + s * 0.08, width: s * 0.44, height: s * 0.34)
        tail1.addRoundedRect(in: r1, cornerSize: CGSize(width: s * 0.12, height: s * 0.12))
        tail1.move(to: CGPoint(x: r1.minX + s * 0.12, y: r1.maxY))
        tail1.addLine(to: CGPoint(x: r1.minX + s * 0.20, y: r1.maxY + s * 0.12))
        context.stroke(tail1, with: ink, lineWidth: 2)

        var tail2 = Path()
        let r2 = CGRect(x: rect.midX - s * 0.02, y: rect.midY, width: s * 0.40, height: s * 0.30)
        tail2.addRoundedRect(in: r2, cornerSize: CGSize(width: s * 0.12, height: s * 0.12))
        tail2.move(to: CGPoint(x: r2.maxX - s * 0.12, y: r2.minY))
        tail2.addLine(to: CGPoint(x: r2.maxX - s * 0.20, y: r2.minY - s * 0.12))
        context.stroke(tail2, with: ink, lineWidth: 2)
    }

    private func drawHourglass(in rect: CGRect, context: inout GraphicsContext, ink: GraphicsContext.Shading, s: CGFloat) {
        let w = s * 0.42, h = s * 0.56
        let left = rect.midX - w / 2, right = rect.midX + w / 2
        let top = rect.midY - h / 2, bottom = rect.midY + h / 2
        var glass = Path()
        glass.move(to: CGPoint(x: left, y: top))
        glass.addLine(to: CGPoint(x: right, y: top))
        glass.addLine(to: CGPoint(x: rect.midX + w * 0.18, y: rect.midY))
        glass.addLine(to: CGPoint(x: right, y: bottom))
        glass.addLine(to: CGPoint(x: left, y: bottom))
        glass.addLine(to: CGPoint(x: rect.midX - w * 0.18, y: rect.midY))
        glass.closeSubpath()
        context.stroke(glass, with: ink, lineWidth: 2)
    }

    private func drawBook(in rect: CGRect, context: inout GraphicsContext, ink: GraphicsContext.Shading, s: CGFloat) {
        var book = Path()
        book.move(to: CGPoint(x: rect.minX + s * 0.1, y: rect.minY + s * 0.16))
        book.addLine(to: CGPoint(x: rect.midX, y: rect.minY + s * 0.24))
        book.addLine(to: CGPoint(x: rect.maxX - s * 0.1, y: rect.minY + s * 0.16))
        book.addLine(to: CGPoint(x: rect.maxX - s * 0.1, y: rect.maxY - s * 0.16))
        book.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - s * 0.24))
        book.addLine(to: CGPoint(x: rect.minX + s * 0.1, y: rect.maxY - s * 0.16))
        book.closeSubpath()
        context.stroke(book, with: ink, lineWidth: 2)
        var spine = Path()
        spine.move(to: CGPoint(x: rect.midX, y: rect.minY + s * 0.24))
        spine.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - s * 0.24))
        context.stroke(spine, with: ink, lineWidth: 1.5)
    }

    private func drawPinwheel(in rect: CGRect, context: inout GraphicsContext, ink: GraphicsContext.Shading, s: CGFloat) {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        for i in 0..<4 {
            let angle = (CGFloat(i) / 4) * 2 * .pi
            let tip = CGPoint(x: c.x + cos(angle) * s * 0.34, y: c.y + sin(angle) * s * 0.34)
            var blade = Path()
            blade.move(to: c)
            blade.addLine(to: CGPoint(x: c.x + cos(angle + 0.5) * s * 0.22, y: c.y + sin(angle + 0.5) * s * 0.22))
            blade.addLine(to: tip)
            blade.closeSubpath()
            context.stroke(blade, with: ink, lineWidth: 1.5)
        }
    }

    private func drawBroom(in rect: CGRect, context: inout GraphicsContext, ink: GraphicsContext.Shading, s: CGFloat) {
        var handle = Path()
        handle.move(to: CGPoint(x: rect.maxX - s * 0.12, y: rect.minY + s * 0.1))
        handle.addLine(to: CGPoint(x: rect.midX + s * 0.06, y: rect.maxY - s * 0.34))
        context.stroke(handle, with: ink, lineWidth: 2)
        var bristles = Path()
        let bx = rect.midX + s * 0.06, by = rect.maxY - s * 0.34
        bristles.move(to: CGPoint(x: bx - s * 0.14, y: by))
        bristles.addLine(to: CGPoint(x: bx + s * 0.14, y: by))
        bristles.addLine(to: CGPoint(x: bx + s * 0.10, y: by + s * 0.16))
        bristles.addLine(to: CGPoint(x: bx - s * 0.10, y: by + s * 0.16))
        bristles.closeSubpath()
        context.stroke(bristles, with: ink, lineWidth: 1.5)
    }

    private func drawCloud(in rect: CGRect, context: inout GraphicsContext, ink: GraphicsContext.Shading, s: CGFloat) {
        let r = s * 0.16
        let puffs = [
            CGPoint(x: rect.midX - r * 1.2, y: rect.midY),
            CGPoint(x: rect.midX, y: rect.midY - r * 0.7),
            CGPoint(x: rect.midX + r * 1.2, y: rect.midY)
        ]
        for p in puffs {
            context.stroke(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: ink, lineWidth: 1.8)
        }
    }
}