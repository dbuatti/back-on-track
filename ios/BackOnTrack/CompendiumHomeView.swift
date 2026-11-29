import SwiftUI

struct CompendiumHomeView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var whisper: WhisperManager

    @State private var showSettings = false
    @State private var zoneCardID = ""
    @State private var expandedDeckCard: String?
    @State private var showQuestionnaire = false
    @State private var dragging: DragState?
    @State private var dragLocation: CGPoint = .zero
    @State private var dragVelocity: CGSize = .zero
    @State private var cardFrames: [String: CGRect] = [:]
    @State private var deckFrame: CGRect = .zero
    @State private var deckHighlighted = false
    @State private var enteredDeck = false
    @State private var armingTask: Task<Void, Never>?
    @State private var shakeCardID: String?
    @State private var previewCard: DayCard?
    @State private var previewSpin: Double = 0
    @Namespace private var cardSpace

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
                .onPreferenceChange(CardFrameKey.self) { cardFrames = $0 }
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
                CardPreview(card: card, namespace: cardSpace, spin: $previewSpin, onPlace: {
                    withAnimation(.easeIn(duration: 0.22)) { previewSpin = 360 }
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 180_000_000)
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                            store.placeCard(card.id, at: store.compendium.board.slots.count)
                            expandedDeckCard = nil
                            previewCard = nil
                            previewSpin = 0
                        }
                        Haptics.gentle()
                        whisper.show("in.")
                    }
                }, onCancel: {
                    withAnimation(.easeIn(duration: 0.22)) { previewSpin = 360 }
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 180_000_000)
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                            previewCard = nil
                            previewSpin = 0
                        }
                        Haptics.tap()
                    }
                })
                .transition(.opacity)
                .zIndex(400)
            }
        }
        .overlay {
            GeometryReader { geo in
                if let drag = dragging {
                    FloatingCard(card: drag.card, velocity: dragVelocity)
                        .position(x: dragLocation.x - geo.frame(in: .global).minX,
                                  y: dragLocation.y - geo.frame(in: .global).minY)
                        .transition(.scale.combined(with: .opacity))
                        .zIndex(300)
                        .allowsHitTesting(false)
                }
            }
            .ignoresSafeArea()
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
                    ZoneCardView(
                        card: card,
                        progress: store.progress(for: card),
                        palette: BotComic.zone(card.kind)
                    ) {
                        zoneCardID = card.id
                    }
                    .background(GeometryReader { geo in
                        Color.clear.preference(key: CardFrameKey.self,
                                              value: [card.id: geo.frame(in: .global)])
                    })
                    .rotationEffect(.degrees(shakeCardID == card.id ? 3 : 0))
                    .animation(.linear(duration: 0.06).repeatCount(3, autoreverses: true), value: shakeCardID)
                    .gesture(
                        DragGesture(minimumDistance: 0, coordinateSpace: .global)
                            .onChanged { value in
                                dragLocation = value.location
                                dragVelocity = value.velocity
                                if armingTask == nil && dragging == nil {
                                    let cardID = card.id
                                    armingTask = Task { @MainActor in
                                        try? await Task.sleep(nanoseconds: 280_000_000)
                                        guard !Task.isCancelled else { return }
                                        guard dragging == nil else { armingTask = nil; return }
                                        if card.kind.isEssential && !store.compendium.mode.allowEssentialDrag {
                                            shakeCardID = cardID
                                            Haptics.locked()
                                            whisper.show("a default. Change it in Settings.")
                                            Task { @MainActor in
                                                try? await Task.sleep(nanoseconds: 200_000_000)
                                                if shakeCardID == cardID { shakeCardID = nil }
                                            }
                                            armingTask = nil
                                            return
                                        }
                                        dragLocation = value.location
                                        withAnimation(.spring(response: 0.18, dampingFraction: 0.86)) {
                                            dragging = DragState(cardID: cardID, card: card)
                                        }
                                        Haptics.gentle()
                                        armingTask = nil
                                    }
                                }
                                let inside = deckFrame.insetBy(dx: -12, dy: -12).contains(value.location)
                                if inside != enteredDeck {
                                    enteredDeck = inside
                                    if inside { Haptics.tap() }
                                }
                                withAnimation(.linear(duration: 0.08)) { deckHighlighted = inside }
                            }
                            .onEnded { value in
                                armingTask?.cancel()
                                armingTask = nil
                                guard dragging != nil else {
                                    if abs(value.translation.width) < 8 && abs(value.translation.height) < 8 {
                                        zoneCardID = card.id
                                    }
                                    withAnimation(.linear(duration: 0.08)) { deckHighlighted = false }
                                    enteredDeck = false
                                    return
                                }
                                let inside = deckFrame.insetBy(dx: -12, dy: -12).contains(value.location)
                                if inside {
                                    withAnimation(.spring(response: 0.22, dampingFraction: 0.86)) {
                                        store.moveCardToDeck(card.id)
                                        dragging = nil
                                    }
                                    Haptics.drop()
                                    whisper.show("back in the deck.")
                                } else {
                                    withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                                        dragging = nil
                                    }
                                    Haptics.tap()
                                }
                                withAnimation(.linear(duration: 0.08)) { deckHighlighted = false }
                                enteredDeck = false
                            }
                    )
                    .opacity(dragging?.cardID == card.id ? 0 : 1)
                    .simultaneousGesture(
                        LongPressGesture(minimumDuration: 0.28)
                            .onEnded { _ in
                                guard dragging == nil else { return }
                                if card.kind.isEssential && !store.compendium.mode.allowEssentialDrag {
                                    shakeCardID = card.id
                                    Haptics.locked()
                                    whisper.show("a default. Change it in Settings.")
                                    Task { @MainActor in
                                        try? await Task.sleep(nanoseconds: 200_000_000)
                                        if shakeCardID == card.id { shakeCardID = nil }
                                    }
                                    return
                                }
                                armingTask?.cancel()
                                armingTask = nil
                                if let f = cardFrames[card.id] {
                                    dragLocation = CGPoint(x: f.midX, y: f.midY)
                                }
                                withAnimation(.spring(response: 0.18, dampingFraction: 0.86)) {
                                    dragging = DragState(cardID: card.id, card: card)
                                }
                                Haptics.gentle()
                            }
                    )
                    .overlay(alignment: .center) {
                        if dragging?.cardID == card.id {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .stroke(BotComic.inkFaint, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                                .frame(height: 80)
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel("\(card.title) lifted.")
                                .accessibilityAction(named: "Drop into deck") {
                                    withAnimation(.spring(response: 0.22, dampingFraction: 0.86)) {
                                        store.moveCardToDeck(card.id)
                                        dragging = nil
                                    }
                                }
                                .accessibilityAction(named: "Cancel") {
                                    withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) { dragging = nil }
                                }
                                .allowsHitTesting(false)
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
                    highlighted: deckHighlighted,
                    namespace: cardSpace,
                    previewID: previewCard?.id,
                    onPullOut: { card in
                        expandedDeckCard = nil
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.74)) {
                            previewCard = card
                        }
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 50_000_000)
                            withAnimation(.easeInOut(duration: 0.6)) { previewSpin = 180 }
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
                    .preference(key: DeckFrameKey.self, value: geo.frame(in: .global))
            }
        }
        .onPreferenceChange(DeckFrameKey.self) { deckFrame = $0 }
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
    var velocity: CGSize = .zero

    private var tilt: Double {
        max(-6, min(6, Double(velocity.width) * 0.04))
    }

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
        .shadow(color: BotComic.ink.opacity(0.34), radius: 24, x: 0, y: 14)
        .rotationEffect(.degrees(tilt))
        .scaleEffect(1.05)
        .opacity(0.97)
        .accessibilityIdentifier("floating-card-\(card.id)")
        .allowsHitTesting(false)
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
    var highlighted: Bool = false
    var namespace: Namespace.ID
    var previewID: String? = nil
    let onPullOut: (DayCard) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let cardWidth: CGFloat = 260
    private let stripHeight: CGFloat = 104
    private let overlap: CGFloat = 76

    var body: some View {
        GeometryReader { container in
            ZStack(alignment: .center) {
                if highlighted {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(BotComic.ink.opacity(0.45), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                        .padding(2)
                        .scaleEffect(1.02)
                        .transition(.opacity)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: -cardWidth + overlap) {
                        ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                            DeckCardView(
                                card: card,
                                lifted: liftedID == card.id,
                                containerWidth: container.size.width,
                                reduceMotion: reduceMotion,
                                hidden: previewID == card.id
                            )
                            .matchedGeometryEffect(id: card.id, in: namespace, isSource: true)
                            .opacity(previewID == card.id ? 0 : 1)
                            .onTapGesture {
                                if liftedID == card.id {
                                    onPullOut(card)
                                } else {
                                    withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
                                        liftedID = card.id
                                    }
                                    Haptics.gentle()
                                }
                            }
                            .zIndex(liftedID == card.id ? 1000 : Double(index))
                            .accessibilityLabel(liftedID == card.id
                                ? "\(card.title). Pull out."
                                : "\(card.title) card. Tap to lift.")
                            .accessibilityHint("Double tap to lift. Double tap again to pull out.")
                        }
                    }
                    .padding(.leading, 12)
                    .padding(.trailing, 80)
                    .padding(.bottom, 8)
                }
                .coordinateSpace(name: "deck")
                .scrollClipDisabled()
                .simultaneousGesture(
                    DragGesture(minimumDistance: 4)
                        .onChanged { _ in
                            if liftedID != nil {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                    liftedID = nil
                                }
                            }
                        }
                )
            }
        }
    }
}

struct DeckCardView: View {
    let card: DayCard
    let lifted: Bool
    let containerWidth: CGFloat
    let reduceMotion: Bool
    var hidden: Bool = false

    private var palette: ZonePalette { BotComic.zone(card.kind) }
    private var reduce: Bool { reduceMotion }

    var body: some View {
        GeometryReader { geo in
            let delta = geo.frame(in: .named("deck")).midX - containerWidth / 2
            let rotation = reduce ? 0 : max(-4, min(4, delta * 0.03))
            let arcY = reduce ? 0 : min(8, abs(delta) * 0.015)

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
            .frame(width: 260, height: lifted ? 150 : 104, alignment: .top)
            .clipped()
            .comicPanel(face: palette.soft, inkX: 5, inkY: 6)
            .comicSpacing(7)
            .rotationEffect(.degrees(lifted ? 0 : rotation), anchor: .bottom)
            .offset(y: (lifted ? -18 : 0) - arcY)
            .scaleEffect(lifted ? 1.02 : 1)
            .animation(.spring(response: lifted ? 0.26 : 0.34, dampingFraction: 0.86), value: lifted)
            .opacity(hidden ? 0 : 1)
        }
        .frame(width: 260, height: lifted ? 150 : 104)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("deck-card-\(lifted ? "expanded-" : "")\(card.id)")
    }
}

/// A centred, medium-sized preview of a deck card. It spins once on arrival,
/// then settles with a clear gap around it so it reads as a card lifted from
/// the deck, not a full screen.
struct CardPreview: View {
    let card: DayCard
    var namespace: Namespace.ID
    @Binding var spin: Double
    let onPlace: () -> Void
    let onCancel: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
            .matchedGeometryEffect(id: card.id, in: namespace, isSource: false)
            .comicPanel(face: palette.soft, inkX: 7, inkY: 8, keyline: 4, stroke: 3)
            .rotation3DEffect(
                .degrees(reduceMotion ? 0 : spin),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.7
            )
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

struct CardFrameKey: PreferenceKey {
    static var defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

struct DeckFrameKey: PreferenceKey {
    static var defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) { value = nextValue() }
}
