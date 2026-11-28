import SwiftUI

struct CompendiumHomeView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var whisper: WhisperManager

    @State private var preview: DayCard?
    @State private var showSettings = false
    @StateObject private var router = ZoneRouter()

    private var cards: [DayCard] { store.displayOrder() }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    board
                    deck
                    footer
                }
                .padding(.horizontal, 18)
                .padding(.top, 6)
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
            .sheet(isPresented: $router.isOpen) {
                ZoneView(cardID: router.cardID)
                    .environmentObject(store)
                    .environmentObject(whisper)
            }
        }
        .sheet(isPresented: $showSettings) {
            CompendiumSettingsView()
                .environmentObject(store)
        }
        .overlay {
            if let preview {
                DeckPreview(card: preview, onPlace: {
                    place(preview)
                    self.preview = nil
                }, onCancel: { self.preview = nil })
                .transition(.opacity)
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
            }
        }
        .padding(.top, 8)
    }

    // MARK: Board

    private var board: some View {
        VStack(spacing: 12) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 12) {
                    ForEach(row) { card in
                        ZoneCardView(
                            card: card,
                            progress: store.progress(for: card),
                            palette: BotComic.zone(card.kind)
                        ) {
                            router.open(card.id)
                        }
                    }
                    if row.count == 1 {
                        Spacer(minLength: 0)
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

    private var rows: [[DayCard]] {
        let items = cards
        guard !items.isEmpty else { return [] }
        var out: [[DayCard]] = []
        var index = 0
        while index < items.count {
            if index == items.count - 1 && items.count % 2 == 1 {
                out.append([items[index]])
            } else {
                out.append(Array(items[index..<min(index + 2, items.count)]))
            }
            index += 2
        }
        return out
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
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(store.compendium.deckCards) { card in
                            DeckCardView(card: card) { preview = card }
                        }
                    }
                    .padding(.trailing, 8)
                    .padding(.bottom, 4)
                }
                .scrollClipDisabled()
            }
        }
        .padding(.top, 4)
    }

    // MARK: Footer

    private var footer: some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider().overlay(BotComic.rule)
            HStack(spacing: 10) {
                Text(store.state.settings.doneForToday == todayKey()
                     ? "The day is closed. Nothing to keep up with."
                     : "When you're done, close the day.")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(BotComic.inkSoft)
                Spacer(minLength: 8)
                Button(store.state.settings.doneForToday == todayKey() ? "Reopen" : "Done") {
                    let isDone = store.state.settings.doneForToday == todayKey()
                    withAnimation(.easeOut(duration: 0.2)) { store.setDoneForToday(!isDone) }
                    Haptics.gentle()
                    whisper.show(isDone ? "back." : "enough.")
                }
                .font(.system(.caption, design: .rounded).weight(.semibold))
                .foregroundStyle(BotComic.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background {
                    let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
                    ZStack {
                        shape.fill(BotComic.ink).offset(x: 2, y: 2)
                        shape.fill(BotComic.paperHi)
                        shape.stroke(BotComic.ink, lineWidth: 1.8)
                    }
                }
                .buttonStyle(ComicPressStyle())
            }
        }
        .padding(.top, 6)
    }

    // MARK: Actions

    private func place(_ card: DayCard) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
            store.placeCard(card.id, at: store.compendium.board.slots.count)
        }
        Haptics.gentle()
        whisper.show("in.")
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
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 6) {
                    VStack(alignment: .leading, spacing: 3) {
                        ComicKicker(text: card.title, color: BotComic.ink.opacity(0.78))
                        Text(card.kind.blurb)
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(BotComic.ink.opacity(0.72))
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 2)
                    Image(systemName: card.kind.systemImage)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(BotComic.ink.opacity(0.8))
                }
                Spacer(minLength: 6)
                DrainBar(remaining: progress.remaining, complete: complete)
            }
            .padding(13)
            .frame(maxWidth: .infinity, minHeight: 122, alignment: .leading)
            .comicPanel(face: complete ? BotComic.settled : palette.face, settled: complete)
            .comicSpacing()
        }
        .buttonStyle(PlainButtonStyle())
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
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: card.kind.systemImage)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(BotComic.ink.opacity(0.8))
                Spacer(minLength: 0)
                ComicKicker(text: card.title, color: BotComic.ink.opacity(0.78))
            }
            .padding(12)
            .frame(width: 112, height: 132, alignment: .leading)
            .comicPanel(face: BotComic.zone(card.kind).soft, inkX: 4, inkY: 5)
            .comicSpacing(6)
        }
        .buttonStyle(ComicPressStyle())
        .accessibilityLabel("\(card.title). Bring it into the day.")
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
