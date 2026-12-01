import SwiftUI

/// The deck, shown as a plain list under a rule. Tap a card
/// to preview it, then bring it into the day; or hold a strip and drag it
/// onto the board. Two viewing styles:
/// - compact: strips the same size as the cards on the table
/// - portrait: full-size portrait cards you swipe through
struct DeckListView: View {
    let cards: [DayCard]
    let style: String
    let onChoose: (DayCard) -> Void
    /// Called when a compact strip is held and dragged out of the deck. The
    /// parent lifts a floating card and tracks the drop on the board.
    var onDragOut: ((DayCard) -> Void)? = nil
    var onDragChanged: ((CGPoint) -> Void)? = nil
    var onDragEnded: ((DayCard, CGPoint) -> Void)? = nil
    @Binding var deckDragging: Bool
    @EnvironmentObject var whisper: WhisperManager

    static func make(cards: [DayCard], style: String, onChoose: @escaping (DayCard) -> Void) -> some View { EmptyView() }


    var body: some View {
        if style == "portrait" {
            portrait
        } else {
            compact
        }
    }

    // Compact: a vertical list of table-sized strips. In compact mode a
    // long-press lifts a strip out so it can be dragged onto the board.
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
                .simultaneousGesture(
                    LongPressGesture(minimumDuration: 0.28, maximumDistance: 12)
                        .onEnded { _ in
                            deckDragging = true
                            whisper.show("lifted")
                            onDragOut?(card)
                        }
                )
                .gesture(
                    DragGesture(minimumDistance: 1, coordinateSpace: .global)
                        .onChanged { value in
                            // Only track once a hold has registered a drag.
                            if deckDragging { onDragChanged?(value.location) }
                        }
                        .onEnded { value in onDragEnded?(card, value.location); whisper.show("dropped") }
                )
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
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 8)
        }
        .scrollClipDisabled()
    }
}