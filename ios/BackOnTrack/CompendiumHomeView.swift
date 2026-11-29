import SwiftUI

struct CompendiumHomeView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var whisper: WhisperManager

    @State private var showSettings = false
    @State private var zoneCardID = ""
    @State private var expandedDeckCard: String?
    @State private var showQuestionnaire = false
    @State private var dragging: DragState?
    @State private var dragOffset: CGSize = .zero
    @State private var deckDropZoneY: CGFloat = .infinity
    @State private var holdRegistered = false
    @State private var previewCard: DayCard?

    private struct DragState: Identifiable {
        let cardID: String
        let card: DayCard
        var id: String { cardID }
    }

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
                .padding(.top, -8)
                .padding(.bottom, 96)
            }
            .background(BotComic.paper.ignoresSafeArea())
            .sheet(isPresented: Binding(
                get: { !zoneCardID.isEmpty },
                set: { if !$0 { zoneCardID = "" } }
            )) {
                ZoneView(cardID: zoneCardID)
                    .environmentObject(store)
                    .environmentObject(whisper)
            }
        }
        .onAppear {
            if store.dayCompass.completedAt == nil
                && !UserDefaults.standard.bool(forKey: "bot.skipQuestionnaire") {
                showQuestionnaire = true
            }
        }
        .sheet(isPresented: $showQuestionnaire) {
            DayCompassView()
                .environmentObject(store)
        }
        .sheet(isPresented: $showSettings) {
            CompendiumSettingsView()
                .environmentObject(store)
                .environmentObject(whisper)
        }
        .overlay {
            if let card = previewCard {
                CardPreview(card: card, onPlace: {
                    store.placeCard(card.id, at: store.compendium.board.slots.count)
                    expandedDeckCard = nil
                    previewCard = nil
                    Haptics.gentle()
                    whisper.show("in.")
                }, onCancel: {
                    previewCard = nil
                })
                .transition(.opacity)
            }
        }
        .overlay(alignment: .top) {
            if let drag = dragging {
                FloatingCard(card: drag.card)
                    .offset(x: dragOffset.width, y: dragOffset.height)
                    .transition(.scale.combined(with: .opacity))
                    .zIndex(300)
                    .allowsHitTesting(false)
            }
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
                Button { showSettings = true } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(BotComic.ink)
                        .frame(width: 40, height: 40)
                        .background(BotComic.paperHi, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(BotComic.ink, lineWidth: 1.5))
                }
                .buttonStyle(ComicPressStyle())
                .accessibilityLabel("Make this day yours")
            }
        }
        .padding(.top, 0)
    }

    // MARK: Board

    private var board: some View {
        VStack(spacing: 14) {
            ForEach(cards) { card in
                if dragging?.cardID != card.id {
                    ZoneCardView(
                        card: card,
                        progress: store.progress(for: card),
                        palette: BotComic.zone(card.kind)
                    ) {
                        zoneCardID = card.id
                    }
                    // Hold, then drag in one continuous touch. The drag starts
                    // from the same finger position, so the card feels picked up.
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                // Once the hold has registered, the card tracks
                                // the finger directly — one continuous motion.
                                if holdRegistered {
                                    withAnimation(.linear(duration: 0.05)) {
                                        dragOffset = value.translation
                                    }
                                }
                            }
                            .onEnded { value in
                                defer { holdRegistered = false }
                                guard holdRegistered else { return }
                                let moved = abs(value.translation.width) + abs(value.translation.height) > 8
                                guard moved else {
                                    // A pure hold leaves the card lifted, ready
                                    // for the user to start pulling.
                                    dragOffset = .zero
                                    return
                                }
                                if value.location.y > deckDropZoneY {
                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                        store.moveCardToDeck(card.id)
                                        dragging = nil
                                    }
                                    Haptics.gentle()
                                    whisper.show("back in the deck.")
                                } else {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                        dragging = nil
                                    }
                                }
                                dragOffset = .zero
                            }
                    )
                    .simultaneousGesture(
                        LongPressGesture(minimumDuration: 0.35)
                            .onEnded { _ in
                                // Essentials stay put unless the user has
                                // explicitly unlocked them in Settings.
                                if card.kind.isEssential && !store.compendium.mode.allowEssentialDrag {
                                    Haptics.locked()
                                    whisper.show("a default. Change it in Settings.")
                                    return
                                }
                                holdRegistered = true
                                withAnimation(.easeOut(duration: 0.12)) {
                                    dragging = DragState(cardID: card.id, card: card)
                                }
                                Haptics.gentle()
                            }
                    )
                } else {
                    // The lifted card leaves a quiet gap in the stack, which
                    // also gives VoiceOver a place to act on the lifted card.
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .stroke(BotComic.inkFaint, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                        .frame(height: 80)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(card.title) lifted.")
                        .accessibilityAction(named: "Drop into deck") {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                store.moveCardToDeck(card.id)
                                dragging = nil
                            }
                        }
                        .accessibilityAction(named: "Cancel") {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { dragging = nil }
                        }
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
                // A real fanned deck: cards overlap, lean slightly, and roll
                // horizontally under the finger. Swipe to browse; tap once to
                // lift a card, twice to pull it out into the preview.
                DeckFanView(
                    cards: store.compendium.deckCards,
                    liftedID: $expandedDeckCard,
                    onPullOut: { card in
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.72)) {
                            previewCard = card
                        }
                        Haptics.gentle()
                    }
                )
                .frame(height: expandedDeckCard == nil ? 118 : 268)
            }
        }
        .padding(.top, 4)
        .background {
            GeometryReader { geo in
                Color.clear
                    .onAppear { deckDropZoneY = geo.frame(in: .global).minY }
                    .onChange(of: geo.frame(in: .global).minY) { _, y in deckDropZoneY = y }
            }
        }
    }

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

// MARK: - Floating card

/// The lifted, smaller version of a board card while it is being dragged.
struct FloatingCard: View {
    let card: DayCard

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: card.kind.systemImage)
                    .font(.system(size: 18, weight: .semibold))
                ComicKicker(text: card.title, color: BotComic.ink.opacity(0.8))
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(width: 200, height: 64, alignment: .leading)
        .comicPanel(face: BotComic.zone(card.kind).face, inkX: 5, inkY: 6)
        .shadow(color: BotComic.ink.opacity(0.28), radius: 18, x: 0, y: 10)
        .rotationEffect(.degrees(-3))
        .opacity(0.95)
        .accessibilityIdentifier("floating-card-\(card.id)")
        .allowsHitTesting(true)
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
        .accessibilityIdentifier("board-card-\(card.id)")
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

/// A fanned deck of overlapping cards. Cards lean slightly, show only their
/// top strip, and roll horizontally under the finger. Tapping lifts one;
/// tapping the lifted one pulls it out for the centred preview.
struct DeckFanView: View {
    let cards: [DayCard]
    @Binding var liftedID: String?
    let onPullOut: (DayCard) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scrollOffset: CGFloat = 0

    private let stripHeight: CGFloat = 104
    private let cardWidth: CGFloat = 300
    private let overlap: CGFloat = 86

    var body: some View {
        GeometryReader { geo in
            let fullWidth = geo.size.width + 24
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: -cardWidth + overlap) {
                    ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                        DeckCardView(
                            card: card,
                            lifted: liftedID == card.id,
                            width: fullWidth,
                            tilt: reduceMotion ? 0 : min(CGFloat(index) * 1.2, 4)
                        )
                        .onTapGesture {
                            if liftedID == card.id {
                                onPullOut(card)
                            } else {
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                                    liftedID = card.id
                                }
                                Haptics.gentle()
                            }
                        }
                        // Later cards sit on top, as in a real deck; the
                        // lifted one floats above everything.
                        .zIndex(liftedID == card.id ? 1000 : Double(index))
                    }
                }
                .padding(.leading, 10)
                .padding(.trailing, 60)
                .padding(.bottom, 8)
            }
            .scrollClipDisabled()
            .simultaneousGesture(
                DragGesture()
                    .onChanged { value in
                        // A rolled deck settles any lifted card first.
                        if liftedID != nil {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                liftedID = nil
                            }
                        }
                        scrollOffset = value.translation.width
                    }
                    .onEnded { _ in scrollOffset = 0 }
            )
        }
    }
}

struct DeckCardView: View {
    let card: DayCard
    let lifted: Bool
    let width: CGFloat
    var tilt: CGFloat = 0

    private var palette: ZonePalette { BotComic.zone(card.kind) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Image(systemName: card.kind.systemImage)
                    .font(.system(size: 24, weight: .light))
                    .foregroundStyle(BotComic.ink.opacity(0.85))
                    .frame(width: 30, alignment: .leading)
                Text(card.title.uppercased())
                    .font(BotComic.kickerFont)
                    .tracking(1.6)
                    .foregroundStyle(BotComic.ink.opacity(0.85))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 0)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(width: width, height: lifted ? 178 : 104, alignment: .top)
        .clipped()
        .comicPanel(face: palette.soft, inkX: 5, inkY: 6)
        .comicSpacing(7)
        .rotationEffect(.degrees(lifted ? 0 : tilt), anchor: .bottomLeading)
        .offset(y: lifted ? -26 : 0)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(lifted ? "\(card.title). Pull out." : "\(card.title) card. Tap to lift.")
        .accessibilityHint("Double tap to lift. Double tap again to pull out.")
        .accessibilityIdentifier("deck-card-\(lifted ? "expanded-" : "")\(card.id)")
    }
}

/// A centred, medium-sized preview of a deck card. It spins once on arrival,
/// then settles with a clear gap around it so it reads as a card lifted from
/// the deck, not a full screen.
struct CardPreview: View {
    let card: DayCard
    let onPlace: () -> Void
    let onCancel: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var spun = false

    private var palette: ZonePalette { BotComic.zone(card.kind) }

    var body: some View {
        ZStack {
            BotComic.ink.opacity(0.34)
                .ignoresSafeArea()
                .onTapGesture(perform: onCancel)
                .accessibilityAction(named: "Cancel") { onCancel() }

            VStack(spacing: 14) {
                Image(systemName: card.kind.systemImage)
                    .font(.system(size: 44, weight: .light))
                    .foregroundStyle(BotComic.ink)
                ComicKicker(text: card.title, color: BotComic.ink)
                Text(card.kind.blurb)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(BotComic.inkSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                ComicButton("Bring it into the day", systemImage: "plus", face: palette.soft, action: onPlace)
                Button("Not now", action: onCancel)
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .foregroundStyle(BotComic.inkSoft)
            }
            .padding(22)
            .frame(width: 280, height: 320)
            .comicPanel(face: palette.soft, inkX: 7, inkY: 8, keyline: 4, stroke: 3)
            .rotation3DEffect(
                .degrees(spun ? 360 : 0),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.7
            )
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.75)) { spun = true }
            }
            .padding(28)
        }
        .gesture(
            DragGesture(minimumDistance: 40)
                .onEnded { value in
                    if value.translation.height > 90 { onCancel() }
                }
        )
    }
}
