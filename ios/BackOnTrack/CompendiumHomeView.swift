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
    @State private var grabOffset: CGSize = .zero
    @State private var pressedID: String?
    @State private var settling = false
    @State private var cardFrames: [String: CGRect] = [:]
    @State private var deckFrame: CGRect = .zero
    @State private var deckCardFrames: [String: CGRect] = [:]
    @State private var targetSlotID: String?
    @State private var targetIsDeck = false
    @State private var shakeCardID: String?
    @State private var suppressTapID: String?
    @State private var previewCard: DayCard?
    @State private var previewOrigin: CGPoint = .zero
    @State private var previewProgress: CGFloat = 0
    @State private var previewSpin: Double = 0

    private struct DragState: Identifiable {
        let cardID: String
        let card: DayCard
        /// Where the card came from, so a cancelled drag can put it back.
        let fromDeck: Bool
        var id: String { cardID }
    }

    /// Updates the live drop-target highlight from the finger position.
    private func updateDropTarget(_ location: CGPoint) {
        let boardTarget = cardFrames.first(where: { $0.value.contains(location) })?.key
        let inDeck = deckFrame.insetBy(dx: -12, dy: -12).contains(location)
        if boardTarget != targetSlotID {
            targetSlotID = boardTarget
            if boardTarget != nil { Haptics.tap() }
        }
        if inDeck != targetIsDeck {
            targetIsDeck = inDeck
            if inDeck { Haptics.tap() }
        }
    }

    /// Lifts a card from either the board or the deck. The floating card is
    /// anchored so it stays under the finger's grab point.
    private func liftCard(_ card: DayCard, fromDeck: Bool) {
        guard dragging == nil else { return }
        if card.kind.isEssential && !fromDeck && !store.compendium.mode.allowEssentialDrag {
            suppressTapID = card.id
            shakeCardID = card.id
            Haptics.locked()
            whisper.show("a default. Change it in Settings.")
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 200_000_000)
                if shakeCardID == card.id { shakeCardID = nil }
            }
            return
        }
        suppressTapID = card.id
        let sourceFrame = fromDeck ? deckCardFrames[card.id] : cardFrames[card.id]
        if let frame = sourceFrame {
            if dragLocation == .zero {
                dragLocation = CGPoint(x: frame.midX, y: frame.midY)
            }
            grabOffset = CGSize(
                width: frame.midX - dragLocation.x,
                height: frame.midY - dragLocation.y
            )
        } else {
            grabOffset = .zero
        }
        settling = false
        withAnimation(.spring(response: 0.22, dampingFraction: 0.86)) {
            dragging = DragState(cardID: card.id, card: card, fromDeck: fromDeck)
        }
        Haptics.gentle()
    }

    /// Tracks the finger while a card is held, including before the lift
    /// completes (for press feedback and the grab point).
    private func trackDrag(_ value: DragGesture.Value, card: DayCard, fromDeck: Bool) {
        if dragging == nil {
            if pressedID != card.id { Haptics.tap() }
            pressedID = card.id
            dragLocation = value.location
            return
        }
        guard dragging?.cardID == card.id else { return }
        dragLocation = value.location
        withAnimation(.linear(duration: 0.12)) { dragVelocity = value.velocity }
        updateDropTarget(value.location)
        let velocity = value.velocity
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 90_000_000)
            if dragging != nil, value.velocity == velocity {
                withAnimation(.easeOut(duration: 0.18)) { dragVelocity = .zero }
            }
        }
    }

    /// Finishes a hold: drops onto a slot or the deck, or settles back.
    private func endDrag(_ value: DragGesture.Value, card: DayCard, fromDeck: Bool) {
        pressedID = nil
        guard dragging?.cardID == card.id else {
            if suppressTapID != card.id,
               abs(value.translation.width) < 10,
               abs(value.translation.height) < 10,
               !fromDeck {
                zoneCardID = card.id
            }
            return
        }
        let drag = dragging!
        let boardTarget = cardFrames.first(where: { $0.value.contains(value.location) })?.key
        let inDeck = deckFrame.insetBy(dx: -12, dy: -12).contains(value.location)
        let deckCardTarget = deckCardFrames.first(where: { $0.value.contains(value.location) })?.key

        if let target = boardTarget, target != card.id {
            let swapped = store.swapCard(card.id, with: target)
            if swapped { Haptics.drop(); whisper.show("swapped.") }
            else { Haptics.locked(); whisper.show("that slot is spoken for.") }
            withAnimation(.spring(response: 0.22, dampingFraction: 0.86)) { dragging = nil }
        } else if inDeck || (deckCardTarget != nil && !fromDeck) {
            store.moveCardToDeck(card.id)
            Haptics.drop()
            whisper.show("back in the deck.")
            withAnimation(.spring(response: 0.22, dampingFraction: 0.86)) { dragging = nil }
        } else {
            // Cancelled: settle back into the source slot.
            let sourceFrame = fromDeck ? deckCardFrames[card.id] : cardFrames[card.id]
            if let frame = sourceFrame {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.70)) {
                    dragLocation = CGPoint(x: frame.midX, y: frame.midY)
                    grabOffset = .zero
                    settling = true
                }
            }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 420_000_000)
                withAnimation(.easeOut(duration: 0.18)) {
                    dragging = nil
                    settling = false
                }
                Haptics.tap()
            }
            _ = drag
        }
        targetSlotID = nil
        targetIsDeck = false
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 800_000_000)
            if suppressTapID == card.id { suppressTapID = nil }
        }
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
                .onPreferenceChange(DeckCardFrameKey.self) { deckCardFrames = $0 }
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
            let skip = UserDefaults.standard.bool(forKey: "bot.skipQuestionnaire")
                || ProcessInfo.processInfo.arguments.contains("-bot.skipQuestionnaire")
            if store.dayCompass.completedAt == nil && !skip {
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
            GeometryReader { geo in
                if let card = previewCard {
                    let centre = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
                    let globalOrigin = geo.frame(in: .global).origin
                    CardPreview(
                        card: card,
                        origin: CGPoint(x: previewOrigin.x - globalOrigin.x,
                                        y: previewOrigin.y - globalOrigin.y),
                        centre: centre,
                        progress: previewProgress,
                        spin: previewSpin,
                        onPlace: { placePreview(card) },
                        onCancel: { cancelPreview(card) }
                    )
                    .zIndex(400)
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(previewCard != nil)
        }
        // Render the held card at the finger's position, offset by where the
        // finger first grabbed it, so it never jumps on lift. The gesture
        // itself lives on the board card so it owns the touch end-to-end.
        .overlay {
            GeometryReader { geo in
                if let drag = dragging {
                    let origin = geo.frame(in: .global).origin
                    FloatingCard(card: drag.card, velocity: dragVelocity, settling: settling)
                        .position(x: dragLocation.x + grabOffset.width - origin.x,
                                  y: dragLocation.y + grabOffset.height - origin.y)
                        .zIndex(300)
                        .allowsHitTesting(false)
                }
            }
            .ignoresSafeArea()
        }
    }

    /// Brings the preview in from its deck slot: grow from the source while
    /// turning over once, then settle centred.
    private func openPreview(_ card: DayCard) {
        previewOrigin = deckCardFrames[card.id].map {
            CGPoint(x: $0.midX, y: $0.midY)
        } ?? .zero
        previewProgress = 0
        previewSpin = 0
        withAnimation(.spring(response: 0.42, dampingFraction: 0.74)) {
            previewCard = card
        }
        // Let the insertion land before the turn begins.
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 60_000_000)
            withAnimation(.spring(response: 0.42, dampingFraction: 0.74)) {
                previewProgress = 1
            }
            // A full turn: the card shows its back mid-flip, then lands
            // front-facing so the text stays readable.
            withAnimation(.easeInOut(duration: 0.65)) {
                previewSpin = 360
            }
        }
        Haptics.gentle()
    }

    /// Reverses the pull-out: turn upright and shrink back toward the deck
    /// slot, then hand the card back to its lifted state in the fan.
    private func cancelPreview(_ card: DayCard) {
        withAnimation(.easeInOut(duration: 0.34)) {
            previewSpin = 720
        }
        withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
            previewProgress = 0
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 340_000_000)
            withAnimation(.easeOut(duration: 0.16)) {
                previewCard = nil
                expandedDeckCard = card.id
                previewSpin = 0
            }
            Haptics.tap()
        }
    }

    /// Turns the card over once more, then commits it to the board.
    private func placePreview(_ card: DayCard) {
        withAnimation(.easeInOut(duration: 0.28)) { previewSpin = 720 }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 260_000_000)
            withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                let placed = store.placeCard(card.id, at: store.compendium.board.slots.count)
                expandedDeckCard = nil
                previewCard = nil
                previewSpin = 0
                previewProgress = 0
                if placed { Haptics.gentle(); whisper.show("in.") }
                else { whisper.show("three cards is the table. Take one out first.") }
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
                Text("\(store.compendium.board.chosenCount) of \(DayBoard.maxChosen) chosen")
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
                        guard suppressTapID != card.id else { return }
                        zoneCardID = card.id
                    }
                    .background(GeometryReader { geo in
                        Color.clear.preference(key: CardFrameKey.self,
                                              value: [card.id: geo.frame(in: .global)])
                    })
                    .rotationEffect(.degrees(shakeCardID == card.id ? 3 : 0))
                    .animation(.linear(duration: 0.06).repeatCount(3, autoreverses: true), value: shakeCardID)
                    .scaleEffect(pressedID == card.id && dragging == nil ? 0.985 : 1)
                    .animation(.easeOut(duration: 0.09), value: pressedID)
                    // The long press ARMS the lift; the drag TRACKS the finger
                    // once lifted. Both live on the card so the touch is owned
                    // end-to-end and nothing leaks through to the zone button.
                    .simultaneousGesture(
                        LongPressGesture(minimumDuration: 0.28, maximumDistance: 12)
                            .onEnded { _ in liftCard(card, fromDeck: false) }
                    )
                    .gesture(
                        DragGesture(minimumDistance: 0, coordinateSpace: .global)
                            .onChanged { value in
                                trackDrag(value, card: card, fromDeck: false)
                            }
                            .onEnded { value in
                                endDrag(value, card: card, fromDeck: false)
                            }
                    )
                    .opacity(dragging?.cardID == card.id ? 0 : 1)
                    .overlay {
                        if dragging != nil, targetSlotID == card.id, dragging?.cardID != card.id {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .stroke(BotComic.ink, style: StrokeStyle(lineWidth: 2.5, dash: [5, 3]))
                                .background(BotComic.ink.opacity(0.06), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                                .animation(.easeOut(duration: 0.10), value: targetSlotID)
                                .allowsHitTesting(false)
                        }
                    }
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

            if store.compendium.board.chosenCount == 0 {
                Text("Load in your cards whenever you want them.")
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(BotComic.inkSoft)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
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
                Text("Every card is on the day.")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(BotComic.inkSoft)
            } else {
                // A real fanned deck: cards overlap, lean slightly, and roll
                // horizontally under the finger. Swipe to browse; tap once to
                // lift a card, twice to pull it out into the preview.
                DeckFanView(
                    cards: store.compendium.deckCards,
                    liftedID: $expandedDeckCard,
                    previewID: previewCard?.id,
                    highlighted: targetIsDeck,
                    onLift: { card in liftCard(card, fromDeck: true) },
                    onTrack: { value, card in trackDrag(value, card: card, fromDeck: true) },
                    onDragEnd: { value, card in endDrag(value, card: card, fromDeck: true) },
                    onPullOut: { card in
                        expandedDeckCard = nil
                        openPreview(card)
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
    var settling: Bool = false

    private var tilt: Double {
        max(-6, min(6, Double(velocity.width) * 0.04))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: card.kind.systemImage)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(BotComic.ink.opacity(0.85))
                ComicKicker(text: card.title, color: BotComic.ink.opacity(0.8))
                Spacer(minLength: 0)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(width: 210, height: 72, alignment: .top)
        .comicPanel(face: BotComic.zone(card.kind).face, inkX: 4, inkY: 5)
        .shadow(color: BotComic.ink.opacity(settling ? 0.18 : 0.30),
                radius: settling ? 12 : 22, x: 0, y: settling ? 6 : 12)
        .rotationEffect(.degrees(settling ? 0 : tilt))
        .scaleEffect(settling ? 0.96 : 1)
        .opacity(settling ? 0.82 : 0.96)
        .animation(.spring(response: 0.34, dampingFraction: 0.70), value: settling)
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
///
/// The fan shape is driven by each card's live position in the named
/// "deck" coordinate space, so it updates every frame while scrolling —
/// the cards pivot past one another rather than simply sliding. All the
/// intensity knobs live in `FanMetrics` so the feel can be tuned in one place.
private enum FanMetrics {
    static let cardWidth: CGFloat = 260
    /// How much one card covers the next. Larger = tighter deck.
    static let overlap: CGFloat = 104
    /// Degrees of lean per point of distance from the fan's centre.
    static let leanPerPoint: CGFloat = 0.042
    /// Cap on a card's lean, in degrees.
    static let maxLean: CGFloat = 5
    /// Points of lift per point of distance from centre.
    static let arcPerPoint: CGFloat = 0.022
    /// Cap on the fan's vertical arc, in points.
    static let maxArc: CGFloat = 9
    /// How much cards shrink toward the edges (0...1 scale reduction at cap).
    static let edgeShrink: CGFloat = 0.04
}

struct DeckFanView: View {
    let cards: [DayCard]
    @Binding var liftedID: String?
    var previewID: String? = nil
    var highlighted: Bool = false
    var onLift: (DayCard) -> Void = { _ in }
    var onTrack: (DragGesture.Value, DayCard) -> Void = { _, _ in }
    var onDragEnd: (DragGesture.Value, DayCard) -> Void = { _, _ in }
    let onPullOut: (DayCard) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
                    LazyHStack(spacing: -FanMetrics.cardWidth + FanMetrics.overlap) {
                        ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                            DeckCardView(
                                card: card,
                                lifted: liftedID == card.id,
                                containerWidth: container.size.width,
                                reduceMotion: reduceMotion,
                                onPullOut: { onPullOut(card) }
                            )
                            // The source card leaves a gap while its preview
                            // is out, so it reads as pulled from the deck.
                            .opacity(previewID == card.id ? 0 : 1)
                            .background(GeometryReader { cardGeo in
                                Color.clear.preference(key: DeckCardFrameKey.self,
                                                      value: [card.id: cardGeo.frame(in: .global)])
                            })
                            .simultaneousGesture(
                                LongPressGesture(minimumDuration: 0.28, maximumDistance: 12)
                                    .onEnded { _ in onLift(card) }
                            )
                            .gesture(
                                DragGesture(minimumDistance: liftedID == card.id ? 400 : 8, coordinateSpace: .global)
                                    .onChanged { value in if liftedID != card.id { onTrack(value, card) } }
                                    .onEnded { value in if liftedID != card.id { onDragEnd(value, card) } }
                            )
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
                            // The leftmost card is the face of the deck; each
                            // card to its right slips behind it. The lifted
                            // one floats above everything.
                            .zIndex(liftedID == card.id ? 1000 : Double(cards.count - index))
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
    var onPullOut: (() -> Void)? = nil

    private var palette: ZonePalette { BotComic.zone(card.kind) }

    var body: some View {
        GeometryReader { geo in
            // Position in the scroll view's named space drives the fan.
            // Because this reads live geometry, it updates every frame as
            // the cards roll — they pivot past one another rather than
            // simply sliding sideways.
            let delta = geo.frame(in: .named("deck")).midX - containerWidth / 2
            let lean = min(FanMetrics.maxLean, abs(delta) * FanMetrics.leanPerPoint)
            let rotation = reduceMotion ? 0 : (delta < 0 ? -lean : lean)
            let arcY = reduceMotion ? 0 : min(FanMetrics.maxArc, abs(delta) * FanMetrics.arcPerPoint)
            let shrink = reduceMotion ? 0 : min(FanMetrics.edgeShrink,
                                                abs(delta) / containerWidth * FanMetrics.edgeShrink * 2)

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
            .frame(width: 260, height: lifted ? 178 : 104, alignment: .top)
            .clipped()
            .comicPanel(face: palette.soft, inkX: 5, inkY: 6)
            .comicSpacing(7)
            .rotationEffect(.degrees(lifted ? 0 : rotation), anchor: .bottom)
            .offset(y: (lifted ? -20 : 0) - arcY)
            .scaleEffect(lifted ? 1.03 : (1 - shrink))
            .shadow(color: lifted ? BotComic.ink.opacity(0.26) : .clear,
                    radius: lifted ? 14 : 0, x: 0, y: lifted ? 8 : 0)
            .animation(.spring(response: lifted ? 0.26 : 0.34, dampingFraction: 0.86), value: lifted)
            .overlay(alignment: .bottom) {
                if lifted, let onPullOut {
                    Button(action: onPullOut) {
                        Text("Pull out")
                            .font(.system(.caption, design: .rounded).weight(.bold))
                            .foregroundStyle(BotComic.ink)
                            .frame(width: 200, height: 36)
                            .background(BotComic.paperHi, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(BotComic.ink, lineWidth: 1.5))
                    }
                    .buttonStyle(ComicPressStyle())
                    .accessibilityIdentifier("deck-pullout-\(card.id)")
                    .padding(.bottom, 10)
                }
            }
        }
        .frame(width: 260, height: 104)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("deck-card-\(lifted ? "expanded-" : "")\(card.id)")
    }
}

/// A centred preview of a deck card. It grows out of the card's own slot in
/// the deck, turns over once, and settles with a clear gap around it. The
/// card keeps its full layout at every frame — only its container scales —
/// so the text never distorts or reads back-to-front.
struct CardPreview: View {
    let card: DayCard
    let origin: CGPoint
    let centre: CGPoint
    let progress: CGFloat
    let spin: Double
    let onPlace: () -> Void
    let onCancel: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var palette: ZonePalette { BotComic.zone(card.kind) }
    private var scale: CGFloat { 0.36 + 0.64 * progress }
    private var position: CGPoint {
        CGPoint(x: origin.x + (centre.x - origin.x) * progress,
                y: origin.y + (centre.y - origin.y) * progress)
    }
    private var scrimOpacity: Double { 0.34 * Double(progress) }

    var body: some View {
        ZStack {
            BotComic.ink.opacity(scrimOpacity)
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
                .degrees(reduceMotion ? 0 : spin),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.7
            )
            .scaleEffect(scale)
            .position(position)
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

struct DeckCardFrameKey: PreferenceKey {
    static var defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}
