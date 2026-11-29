import SwiftUI

struct CompendiumHomeView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var whisper: WhisperManager

    @State private var showSettings = false
    @State private var zoneCardID = ""
    @State private var expandedDeckCard: String?

    private var cards: [DayCard] { store.displayOrder() }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    board
                    deck
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 96)
            }
            .background(BotComic.paper.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "slider.horizontal.3")
                            .foregroundStyle(BotComic.ink)
                    }
                    .accessibilityLabel("Make this day yours")
                }
            }
            .sheet(isPresented: Binding(
                get: { !zoneCardID.isEmpty },
                set: { if !$0 { zoneCardID = "" } }
            )) {
                ZoneView(cardID: zoneCardID)
                    .environmentObject(store)
                    .environmentObject(whisper)
            }
        }
        .sheet(isPresented: $showSettings) {
            CompendiumSettingsView()
                .environmentObject(store)
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(greeting)
                .font(BotComic.greetingFont)
                .foregroundStyle(BotComic.ink)
            HStack(spacing: 8) {
                Text(todayString)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(BotComic.inkSoft)
                Spacer()
                Text("\(cards.count) of \(DayBoard.maxSlots)")
                    .font(.system(.caption, design: .rounded).weight(.semibold))
                    .foregroundStyle(BotComic.inkFaint)
            }
        }
        .padding(.top, 0)
    }

    // MARK: Board

    private var board: some View {
        VStack(spacing: 14) {
            ForEach(cards) { card in
                ZoneCardView(
                    card: card,
                    progress: store.progress(for: card),
                    palette: BotComic.zone(card.kind)
                ) {
                    zoneCardID = card.id
                }
            }

            if store.canAddCard {
                Button { showSettings = true } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus")
                        Text("Room for one more")
                    }
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(BotComic.inkSoft)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .strokeBorder(
                                BotComic.inkFaint,
                                style: StrokeStyle(lineWidth: 2, dash: [6, 5])
                            )
                    }
                    .padding(.trailing, 5)
                    .padding(.bottom, 6)
                }
                .buttonStyle(ComicPressStyle())
                .accessibilityLabel("Add another card to the day")
            }
        }
    }

    // MARK: Deck

    private var deck: some View {
        VStack(alignment: .leading, spacing: 10) {
            ComicKicker(text: "The deck")
            if store.compendium.deckCards.isEmpty {
                Text("Every card is on the day. That's a full table.")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(BotComic.inkSoft)
            } else {
                Text("Tap one to bring it in. Nothing is locked.")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(BotComic.inkSoft)
                // Cards fill the full width of the deck; only the top third is
                // visible, like a real deck seen from above. Tap to lift one.
                GeometryReader { geo in
                    let cardWidth = geo.size.width - 24
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 14) {
                            ForEach(store.compendium.deckCards) { card in
                                DeckCardView(
                                    card: card,
                                    expanded: expandedDeckCard == card.id,
                                    width: cardWidth
                                ) {
                                    if expandedDeckCard == card.id {
                                        store.placeCard(card.id, at: store.compendium.board.slots.count)
                                        expandedDeckCard = nil
                                        Haptics.gentle()
                                        whisper.show("in.")
                                    } else {
                                        withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                                            expandedDeckCard = card.id
                                        }
                                        Haptics.gentle()
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.bottom, 8)
                    }
                    .scrollClipDisabled()
                }
                .frame(height: expandedDeckCard == nil ? 86 : 268)
            }
        }
        .padding(.top, 4)
    }

    // MARK: Footer

    // MARK: Actions

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        if hour < 12 { return "Good morning." }
        if hour < 17 { return "Good afternoon." }
        return "Good evening."
    }

    private var todayString: String {
        let f = DateFormatter()
        f.dateStyle = .full
        return f.string(from: Date())
    }
}

// MARK: - Stable zone router

/// A small observable object so the navigation state survives view rebuilds.
final class ZoneRouter: ObservableObject {
    @Published var isOpen = false
    @Published var cardID = ""

    func open(_ id: String) {
        cardID = id
        isOpen = true
    }

    func close() { isOpen = false }
}

// MARK: - Zone card

struct ZoneCardView: View {
    let card: DayCard
    let progress: CardProgress
    let palette: ZonePalette
    let onTap: () -> Void

    private var complete: Bool { progress.isComplete }

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top, spacing: 6) {
                    VStack(alignment: .leading, spacing: 2) {
                        ComicKicker(text: card.title, color: BotComic.ink.opacity(0.78))
                        Text(card.kind.blurb)
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(BotComic.ink.opacity(0.72))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 2)
                    Image(systemName: card.kind.systemImage)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(BotComic.ink.opacity(0.8))
                }
                Spacer(minLength: 0)
            }
            .padding(13)
            .frame(maxWidth: .infinity, minHeight: 80, alignment: .leading)
            .background {
                // The whole card is the bar: its face is the remaining colour,
                // and the drained part is covered by the settled grey.
                GeometryReader { geo in
                    let remaining = min(1, max(0, progress.remaining))
                    ZStack(alignment: .leading) {
                        Rectangle().fill(BotComic.settled)
                        Rectangle()
                            .fill(complete ? BotComic.settled : palette.face)
                            .frame(width: geo.size.width * remaining)
                        if !complete && remaining < 0.999 {
                            Rectangle()
                                .fill(BotComic.ink.opacity(0.45))
                                .frame(width: 2)
                                .offset(x: geo.size.width * remaining - 1)
                        }
                    }
                    .allowsHitTesting(false)
                }
            }
            .comicPanel(face: .clear, settled: complete, bare: true)
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(BotComic.ink, lineWidth: 2.5)
                    .allowsHitTesting(false)
            )
            .comicSpacing()
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(.isButton)
    }

    private var accessibilityText: String {
        if complete { return "\(card.title). Complete." }
        if progress.isEmpty { return "\(card.title). Nothing here yet. Open the zone." }
        return "\(card.title). \(progress.done) of \(progress.total) done. Open the zone."
    }
}

struct DrainBar: View {
    let remaining: Double
    var complete: Bool = false
    var height: CGFloat = 9

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(BotComic.ink.opacity(0.10))
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(BotComic.ink.opacity(complete ? 0.16 : 0.52))
                    .frame(width: max(0, geo.size.width * min(1, max(0, remaining))))
            }
            .overlay(
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .stroke(BotComic.ink, lineWidth: 1.5)
            )
        }
        .frame(height: height)
    }
}

// MARK: - Deck

struct DeckCardView: View {
    let card: DayCard
    let expanded: Bool
    let width: CGFloat
    let onTap: () -> Void

    private var palette: ZonePalette { BotComic.zone(card.kind) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: card.kind.systemImage)
                    .font(.system(size: 24, weight: .light))
                    .foregroundStyle(BotComic.ink.opacity(0.85))
                    .frame(width: 30, alignment: .leading)
                // Allowed to run past the edge and be cut off — that is the look.
                Text(card.title.uppercased())
                    .font(BotComic.kickerFont)
                    .tracking(1.6)
                    .foregroundStyle(BotComic.ink.opacity(0.85))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 0)
            }

            if expanded {
                Text(card.kind.blurb)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(BotComic.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                ComicButton("Bring it into the day", systemImage: "plus", face: palette.soft, action: onTap)
            }
        }
        .padding(16)
        .frame(width: width, height: expanded ? 250 : 104, alignment: .top)
        .clipped()
        .comicPanel(face: palette.soft, inkX: 5, inkY: 6)
        .comicSpacing(7)
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .zIndex(expanded ? 200 : 0)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(expanded ? "\(card.title). Bring it into the day." : "\(card.title) card. Tap to expand.")
    }
}

struct DeckPreview: View {
    let card: DayCard
    let onPlace: () -> Void
    let onCancel: () -> Void

    var body: some View {
        ZStack {
            BotComic.ink.opacity(0.35)
                .ignoresSafeArea()
                .onTapGesture(perform: onCancel)

            VStack(spacing: 16) {
                Image(systemName: card.kind.systemImage)
                    .font(.system(size: 34, weight: .light))
                    .foregroundStyle(BotComic.ink)
                ComicKicker(text: card.title, color: BotComic.ink)
                Text(card.kind.blurb)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(BotComic.inkSoft)
                    .multilineTextAlignment(.center)

                ComicButton("Bring it into the day", systemImage: "plus", face: BotComic.zone(card.kind).face, action: onPlace)
                Button("Not now", action: onCancel)
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .foregroundStyle(BotComic.inkSoft)
            }
            .padding(22)
            .frame(maxWidth: 300)
            .comicPanel(face: BotComic.paperHi, inkX: 7, inkY: 8, keyline: 4, stroke: 3)
            .padding(28)
        }
    }
}
