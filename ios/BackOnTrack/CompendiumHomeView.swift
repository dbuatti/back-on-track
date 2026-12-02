import SwiftUI

struct CompendiumHomeView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var whisper: WhisperManager

    @State private var showSettings = false
    @State private var zoneCardID = ""
    @State private var showQuestionnaire = false
    @State private var dragging: DragState?
    @State private var dragLocation: CGPoint = .zero
    @State private var dragVelocity: CGSize = .zero
    @State private var grabOffset: CGSize = .zero
    @State private var grabReady = false
    @State private var pressedID: String?
    @State private var settling = false
    @State private var cardFrames: [String: CGRect] = [:]
    @State private var targetSlotID: String?
    @State private var shakeCardID: String?
    @State private var suppressTapID: String?
    @State private var previewCard: DayCard?
    @State private var deckFrame: CGRect = .zero
    @State private var deckDragCard: DayCard?
    @State private var deckDragging: Bool = false
    @State private var deckCardFrames: [String: CGRect] = [:]
    @State private var targetIsDeck = false
    @State private var expandedDeckCard: String?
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
        // The long press carries no location, so the grab point is measured
        // from the first drag event instead (see trackDrag). Never derive it
        // from the last drag's leftover position.
        grabReady = false
        grabOffset = .zero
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
        if !grabReady {
            grabReady = true
            let sourceFrame = fromDeck ? deckCardFrames[card.id] : cardFrames[card.id]
            if let frame = sourceFrame {
                // Anchor the card's centre where it sat relative to the finger
                // at the moment the drag began, but never further than the
                // card's own bounds (so a touch near the edge cannot fling it).
                let dx = min(max(value.startLocation.x - frame.midX, -frame.width / 2), frame.width / 2)
                let dy = min(max(value.startLocation.y - frame.midY, -frame.height / 2), frame.height / 2)
                grabOffset = CGSize(width: -dx, height: -dy)
            }
        }
        dragLocation = value.location
        dragVelocity = value.velocity
        updateDropTarget(value.location)
    }

    /// Finishes a hold: drops onto a slot or the deck, or settles back.
    /// Always resolves `dragging` so a card can never be left "frozen" mid-air.
    private func endDrag(_ value: DragGesture.Value, card: DayCard, fromDeck: Bool) {
        pressedID = nil
        guard let drag = dragging, drag.cardID == card.id else {
            // Never lifted: a short tap still opens the zone via the Button.
            if suppressTapID != card.id,
               abs(value.translation.width) < 10,
               abs(value.translation.height) < 10,
               !fromDeck {
                zoneCardID = card.id
            }
            return
        }
        let moved = abs(value.translation.width) + abs(value.translation.height)
        // A stationary release right after the lift settles the card back.
        if moved < 10 {
            settleBack(card, fromDeck: fromDeck)
            return
        }
        let boardTarget = cardFrames.first(where: { $0.value.contains(value.location) })?.key

        if let target = boardTarget, target != card.id {
            // Dropped onto another board card: swap places.
            let swapped = store.swapCard(card.id, with: target)
            if swapped { Haptics.drop(); whisper.show("swapped.") }
            else { Haptics.locked(); whisper.show("that slot is spoken for.") }
        } else if boardTarget == card.id {
            // Released back over itself: cancel, settle into the slot.
            settleBack(card, fromDeck: fromDeck)
        } else {
            // Released over the deck or empty space: back to the deck.
            store.moveCardToDeck(card.id)
            Haptics.drop()
            whisper.show("back in the deck.")
        }
        withAnimation(.spring(response: 0.22, dampingFraction: 0.86)) { dragging = nil }
        targetSlotID = nil
        targetIsDeck = false
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 800_000_000)
            if suppressTapID == card.id { suppressTapID = nil }
        }
    }

    /// Settles a lifted card back into its source slot (cancelled drag).
    private func settleBack(_ card: DayCard, fromDeck: Bool) {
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
            // A held card must own the touch, so the page must not scroll
            // underneath it. Without this the ScrollView steals the drag
            // half way through and the card only nudges.
            .scrollDisabled(deckDragging || dragging != nil)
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
            if !store.dayCompassCompletedToday && !skip {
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
        // itself lives on the card so it owns the touch end-to-end.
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
                if let card = deckDragCard {
                    let origin = geo.frame(in: .global).origin
                    FloatingCard(card: card, velocity: dragVelocity, settling: false)
                        .position(x: dragLocation.x - origin.x,
                                  y: dragLocation.y - origin.y)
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
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(greeting)
                    .font(BotComic.greetingFont)
                    .foregroundStyle(BotComic.ink)
                Spacer(minLength: 0)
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
            HStack(spacing: 8) {
                Text(todayString)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(BotComic.inkSoft)
                Spacer()
                Text("\(store.compendium.board.chosenCount) of \(DayBoard.maxChosen) chosen")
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
                        palette: BotComic.zone(card.kind),
                        onTap: {
                            guard suppressTapID != card.id else { return }
                            zoneCardID = card.id
                        },
                        onTakeOut: takeOutAction(for: card)
                    )
                    .background(GeometryReader { geo in
                        Color.clear.preference(key: CardFrameKey.self,
                                              value: [card.id: geo.frame(in: .global)])
                    })
                    .rotationEffect(.degrees(shakeCardID == card.id ? 3 : 0))
                    .animation(.linear(duration: 0.06).repeatCount(3, autoreverses: true), value: shakeCardID)
                    .scaleEffect(pressedID == card.id && dragging == nil ? 0.985 : 1)
                    .animation(.easeOut(duration: 0.09), value: pressedID)
                    // One gesture: long-press arms the lift, then the drag owns
                    // the touch until release. Nothing claims the finger before
                    // lift, so scrolling a card never locks the page, and a
                    // held card always follows the finger to its drop.
                    .gesture(
                        LongPressGesture(minimumDuration: 0.28, maximumDistance: .greatestFiniteMagnitude)
                            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
                            .onChanged { value in
                                guard case .second(true, let drag?) = value else { return }
                                if dragging == nil {
                                    liftCard(card, fromDeck: false)
                                }
                                guard dragging?.cardID == card.id else { return }
                                trackDrag(drag, card: card, fromDeck: false)
                            }
                            .onEnded { value in
                                if case .second(true, let drag?) = value {
                                    endDrag(drag, card: card, fromDeck: false)
                                } else if dragging?.cardID == card.id {
                                    // Lifted but released without a drag move:
                                    // settle back so the card can't freeze mid-air.
                                    settleBack(card, fromDeck: false)
                                }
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
                VStack(alignment: .leading, spacing: 10) {
                    Text("The table is empty.")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(BotComic.ink)
                    Text("Pull a card from the deck below, or tap one to preview it first.")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(BotComic.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 10)
                .padding(.horizontal, 4)
                .comicPanel(face: BotComic.paperHi, flat: true)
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
            Divider().overlay(BotComic.ink.opacity(0.35))
            if store.compendium.deckCards.isEmpty {
                Text("Every card is on the day.")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(BotComic.inkSoft)
            } else {
                DeckListView(
                    cards: store.compendium.deckCards,
                    style: store.compendium.mode.deckStyle,
                    onChoose: { openPreview($0) },
                    onDragOut: { card, location in
                        deckDragCard = card
                        dragLocation = location
                        targetSlotID = nil
                        targetIsDeck = true
                    },
                    onDragChanged: { location in
                        dragLocation = location
                        updateDropTarget(location)
                    },
                    onDragEnded: { card, location in endDeckDrag(card, at: location) },
                    deckDragging: $deckDragging
                )
            }
        }
        // The deck's own frame, so "dropped on the board" can be told apart
        // from "dropped back into the deck". Measured on the deck alone: the
        // whole page's frame would contain every drop.
        .background {
            GeometryReader { geo in
                Color.clear.preference(key: DeckFrameKey.self, value: geo.frame(in: .global))
            }
        }
        .onPreferenceChange(DeckFrameKey.self) { deckFrame = $0 }
    }

    // MARK: Actions

    private func takeOutAction(for card: DayCard) -> (() -> Void)? {
        guard !card.kind.isEssential || store.compendium.mode.allowEssentialDrag else { return nil }
        return {
            store.moveCardToDeck(card.id)
            Haptics.gentle()
            whisper.show("back in the deck.")
        }
    }

    private func endDeckDrag(_ card: DayCard, at location: CGPoint) {
        deckDragCard = nil
        deckDragging = false
        targetSlotID = nil
        targetIsDeck = false

        // Dropped back over the deck: leave it where it was.
        if deckFrame.insetBy(dx: -12, dy: -12).contains(location) { return }

        // Dropped onto the day: bring it onto the board.
        var index = store.compendium.board.slots.count
        if let over = cardFrames.first(where: { $0.value.contains(location) })?.key,
           let slot = store.compendium.board.slots.firstIndex(of: over),
           slot < index {
            index = slot
        }

        if store.placeCard(card.id, at: index) {
            Haptics.drop()
            whisper.show("in.")
        } else {
            whisper.show("three cards is the table. Take one out first.")
        }
    }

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
                ZoneGlyph(kind: card.kind, size: 18, color: BotComic.ink)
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
    var onTakeOut: (() -> Void)? = nil

    private var complete: Bool { progress.isComplete }

    var body: some View {
        ZStack(alignment: .topTrailing) {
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
                        ZoneGlyph(kind: card.kind, size: 16, color: BotComic.ink)
                            .frame(width: 18, height: 18)
                    }
                    Spacer(minLength: 0)
                }
                .padding(13)
                .frame(maxWidth: .infinity, minHeight: 80, alignment: .leading)
                .background {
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

            if let onTakeOut {
                Button(action: onTakeOut) {
                    Image(systemName: "minus.circle")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(BotComic.ink.opacity(0.7))
                        .frame(width: 32, height: 32)
                        .background(BotComic.paperHi.opacity(0.9), in: Circle())
                }
                .buttonStyle(ComicPressStyle())
                .accessibilityLabel("Take \(card.title) out of the day")
            }
        }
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
                ZoneGlyph(kind: card.kind, size: 44, color: BotComic.ink)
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
                    .accessibilityIdentifier("preview-not-now")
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
