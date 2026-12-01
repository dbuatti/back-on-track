import SwiftUI

/// The deck, shown as a plain list under a rule. Tap a card to preview it,
/// then bring it into the day; or hold a card and drag it onto the board.
/// Two viewing styles:
/// - compact: strips the same size as the cards on the table
/// - portrait: full-size portrait cards you swipe through
struct DeckListView: View {
    let cards: [DayCard]
    let style: String
    let onChoose: (DayCard) -> Void
    /// Called when a card is held and starts moving. Carries the lift point so
    /// the floating card appears under the finger with no jump.
    var onDragOut: ((DayCard, CGPoint) -> Void)? = nil
    var onDragChanged: ((CGPoint) -> Void)? = nil
    var onDragEnded: ((DayCard, CGPoint) -> Void)? = nil
    /// True while a deck card is held. The page uses it to stop scrolling so
    /// the drag owns the touch from start to finish.
    @Binding var deckDragging: Bool

    var body: some View {
        if style == "portrait" {
            portrait
        } else {
            compact
        }
    }

    // Compact: a vertical list of table-sized strips.
    private var compact: some View {
        VStack(spacing: 8) {
            ForEach(cards) { card in
                Button { onChoose(card) } label: {
                    HStack(spacing: 10) {
                        ZoneGlyph(kind: card.kind, size: 18, color: BotComic.ink)
                        ComicKicker(text: card.title, color: BotComic.ink.opacity(0.8))
                        Spacer(minLength: 0)
                    }
                    .padding(13)
                    .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                    .comicPanel(face: BotComic.zone(card.kind).soft, inkX: 4, inkY: 5)
                    .comicSpacing(6)
                }
                .buttonStyle(ComicPressStyle())
                .accessibilityLabel("\(card.title). Preview.")
                .accessibilityIdentifier("deck-card-\(card.id)")
                .modifier(DeckDragModifier(
                    card: card,
                    dragging: $deckDragging,
                    onLift: onDragOut,
                    onMove: onDragChanged,
                    onDrop: onDragEnded
                ))
                .background(deckFrameReader(for: card))
            }
        }
    }

    // Portrait: full-size cards, swipe left/right.
    private var portrait: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                ForEach(cards) { card in
                    Button { onChoose(card) } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            ZoneGlyph(kind: card.kind, size: 40, color: BotComic.ink)
                            Spacer(minLength: 0)
                            ComicKicker(text: card.title, color: BotComic.ink.opacity(0.8))
                            Text(card.kind.blurb)
                                .font(.system(.caption, design: .rounded))
                                .foregroundStyle(BotComic.inkSoft)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(18)
                        .frame(width: 220, height: 300, alignment: .leading)
                        .comicPanel(face: BotComic.zone(card.kind).soft, inkX: 6, inkY: 7)
                        .comicSpacing(8)
                    }
                    .buttonStyle(ComicPressStyle())
                    .accessibilityLabel("\(card.title). Preview.")
                    .accessibilityIdentifier("deck-card-\(card.id)")
                    .modifier(DeckDragModifier(
                        card: card,
                        dragging: $deckDragging,
                        onLift: onDragOut,
                        onMove: onDragChanged,
                        onDrop: onDragEnded
                    ))
                    .background(deckFrameReader(for: card))
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 8)
        }
        .scrollClipDisabled()
        .scrollDisabled(deckDragging)
    }

    private func deckFrameReader(for card: DayCard) -> some View {
        GeometryReader { geo in
            Color.clear.preference(
                key: DeckCardFrameKey.self,
                value: [card.id: geo.frame(in: .global)]
            )
        }
    }
}

/// One gesture for "hold, then drag".
///
/// A long press and a drag as two separate recognisers fight each other, and
/// the enclosing `ScrollView` can win the tug of war part way through the move
/// (the card "nudges" and stops). Here the long press only *arms* the drag,
/// and the drag itself reports every touch from down to release:
/// - a quick tap never moves, so the button's own action still opens preview;
/// - holding arms the drag before any movement;
/// - the card lifts on the first movement and follows the finger to the drop.
private struct DeckDragModifier: ViewModifier {
    let card: DayCard
    @Binding var dragging: Bool
    var onLift: ((DayCard, CGPoint) -> Void)?
    var onMove: ((CGPoint) -> Void)?
    var onDrop: ((DayCard, CGPoint) -> Void)?

    @State private var armed = false
    @State private var lifted = false

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .simultaneousGesture(
                LongPressGesture(minimumDuration: 0.30, maximumDistance: 30)
                    .onEnded { _ in armed = true }
            )
            .simultaneousGesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .global)
                    .onChanged { value in
                        guard armed else { return }
                        if !lifted {
                            lifted = true
                            dragging = true
                            Haptics.gentle()
                            onLift?(card, value.startLocation)
                        }
                        onMove?(value.location)
                    }
                    .onEnded { value in
                        if armed, lifted {
                            onDrop?(card, value.location)
                        }
                        armed = false
                        lifted = false
                        dragging = false
                    }
            )
    }
}
