import SwiftUI

struct CompendiumSettingsView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var whisper: WhisperManager
    @Environment(\.dismiss) private var dismiss
    @State private var showDayCompass = false

    private var boardCards: [DayCard] { store.compendium.boardCards }
    private var deckCards: [DayCard] { store.compendium.deckCards }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Morning and Daily anchors are always here. Add up to three more cards whenever you want them — nothing they hold is lost.")
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(BotComic.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)

                    boardSection
                    deckSection
                    feelSection

                    ComicButton("Find my best cards", systemImage: "sparkles") {
                        showDayCompass = true
                    }
                    .sheet(isPresented: $showDayCompass) {
                        DayCompassView()
                            .environmentObject(store)
                    }

                    resetSection
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 32)
            }
            .background(BotComic.paper.ignoresSafeArea())
            .navigationTitle("Make this day yours")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                }
            }
        }
    }

    // MARK: On the day

    private var boardSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                ComicKicker(text: "On the day", color: BotComic.ink)
                Spacer()
                Text("\(boardCards.count) / \(DayBoard.maxSlots)")
                    .font(.system(.caption, design: .rounded).weight(.semibold))
                    .foregroundStyle(BotComic.inkFaint)
            }

            ForEach(Array(boardCards.enumerated()), id: \.element.id) { index, card in
                boardRow(card, index: index)
                if index != boardCards.count - 1 {
                    Divider().overlay(BotComic.rule)
                }
            }

            if boardCards.isEmpty {
                Text("The table is empty. Add a card from the deck below.")
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(BotComic.inkSoft)
            }
        }
        .padding(16)
        .comicPanel()
        .comicSpacing()
    }

    private func boardRow(_ card: DayCard, index: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                Image(systemName: card.kind.systemImage)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(BotComic.ink.opacity(0.8))
                    .frame(width: 22)

                VStack(alignment: .leading, spacing: 2) {
                    Text(store.displayTitle(for: card))
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(BotComic.ink)
                    if card.kind == .addiction {
                        Text("daily time • rolls over")
                            .font(.system(.caption2, design: .rounded))
                            .foregroundStyle(BotComic.inkFaint)
                    } else {
                    Picker("", selection: Binding(
                        get: { card.progressMode },
                        set: { store.setCardProgressMode(card.id, mode: $0) }
                    )) {
                        Text("checklist").tag(ProgressMode.tasks)
                        Text("timer").tag(ProgressMode.timer)
                        Text("one tap").tag(ProgressMode.manual)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .tint(BotComic.ink)
                    .frame(width: 200)
                    .accessibilityLabel("\(card.title) progress type")
                    }
                }

                Spacer(minLength: 6)

                Menu {
                    Button("Move up") { store.moveSlot(from: index, to: max(0, index - 1)) }
                        .disabled(index == 0)
                    Button("Move down") { store.moveSlot(from: index, to: min(boardCards.count - 1, index + 1)) }
                        .disabled(index == boardCards.count - 1)
                    Divider()
                    Button("Put in the deck") { store.moveCardToDeck(card.id) }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.title3)
                        .foregroundStyle(BotComic.inkSoft)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("\(card.title) options")
            }

            // Timer cards get their own stretch length. The Time card's bank
            // is a daily allowance, not a timer, so it never shows here.
            if card.progressMode == .timer {
                HStack(spacing: 8) {
                    Text("Stretch")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(BotComic.inkSoft)
                    Spacer(minLength: 4)
                    ForEach([15, 25, 45, 90], id: \.self) { minutes in
                        Button("\(minutes)") {
                            store.setTimerLength(card, minutes: Double(minutes))
                            Haptics.gentle()
                        }
                        .font(.system(.caption2, design: .rounded).weight(.bold))
                        .foregroundStyle(
                            Int((store.timer(for: card.id)?.plannedSeconds ?? card.plannedMinutes * 60) / 60) == minutes
                            ? BotComic.paperHi : BotComic.inkSoft
                        )
                        .frame(width: 38, height: 30)
                        .background {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(Int((store.timer(for: card.id)?.plannedSeconds ?? card.plannedMinutes * 60) / 60) == minutes
                                      ? BotComic.ink : BotComic.paperLo)
                        }
                        .accessibilityLabel("\(minutes) minutes")
                    }
                }
                .padding(.leading, 34)
            }
        }
    }

    // MARK: Deck

    private var deckSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            ComicKicker(text: "The deck", color: BotComic.ink)

            if deckCards.isEmpty {
                Text("Everything is on the day.")
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(BotComic.inkSoft)
            }

            ForEach(deckCards) { card in
                HStack(spacing: 12) {
                    Image(systemName: card.kind.systemImage)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(BotComic.ink.opacity(0.8))
                        .frame(width: 22)
                    Text(card.title)
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(BotComic.ink)
                    Spacer(minLength: 6)
                    Button {
                        store.placeCard(card.id, at: boardCards.count)
                        Haptics.gentle()
                    } label: {
                        Text("Add")
                            .font(.system(.caption, design: .rounded).weight(.bold))
                            .foregroundStyle(store.canAddCard ? BotComic.ink : BotComic.inkFaint)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .overlay(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .stroke(BotComic.inkFaint, lineWidth: 1.5)
                            )
                    }
                    .buttonStyle(ComicPressStyle())
                    .disabled(!store.canAddCard)
                }
            }

            if !store.canAddCard {
                Text("The table holds five. Put one back in the deck first.")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(BotComic.inkFaint)
            }
        }
        .padding(16)
        .comicPanel()
        .comicSpacing()
    }

    // MARK: Feel

    private var feelSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            ComicKicker(text: "Feel", color: BotComic.ink)

            artDirectionSection

            Divider().overlay(BotComic.rule)

            VStack(alignment: .leading, spacing: 6) {
                Text("Deck view")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(BotComic.ink)
                Picker("Deck view", selection: Binding(
                    get: { store.compendium.mode.deckStyle },
                    set: { store.setDeckStyle($0) }
                )) {
                    Text("Strips").tag("compact")
                    Text("Portrait cards").tag("portrait")
                }
                .pickerStyle(.segmented)
                .tint(BotComic.ink)
                .accessibilityLabel("Deck view")
            }

            Toggle(isOn: Binding(
                get: { store.compendium.mode.askUrgeFirst },
                set: { store.setAskUrgeFirst($0) }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ask about the urge first")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(BotComic.ink)
                    Text("A quiet check before you spend Time on the thing.")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(BotComic.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(BotComic.ink)
            .accessibilityLabel("Ask about the urge first")

            Toggle(isOn: Binding(
                get: { store.compendium.mode.allowEssentialDrag },
                set: { store.setAllowEssentialDrag($0) }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Move the defaults too")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(BotComic.ink)
                    Text("Off keeps Morning and Daily anchors in place. Turn on to drag them like any other card.")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(BotComic.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(BotComic.ink)
            .accessibilityLabel("Allow moving the default cards")

            Divider().overlay(BotComic.rule)

            Toggle(isOn: Binding(
                get: { store.compendium.board.sinkCompleted },
                set: { store.setSinkCompleted($0) }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Finished cards sink")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(BotComic.ink)
                    Text("Off keeps the table still. Either way nothing moves until you finish something.")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(BotComic.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(BotComic.ink)

            Divider().overlay(BotComic.rule)

            Toggle(isOn: Binding(
                get: { store.compendium.mode.autoEnabled },
                set: { store.setAutoWindDown($0) }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Wind down comes in by itself")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(BotComic.ink)
                    Text("The whole app turns to the evening side. One tap brings the day back.")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(BotComic.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(BotComic.ink)

            if store.compendium.mode.autoEnabled {
                HStack(spacing: 10) {
                    Text("Starts at")
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(BotComic.inkSoft)
                    Picker("Starts at", selection: Binding(
                        get: { store.compendium.mode.autoAtHour },
                        set: { store.setWindDownHour($0) }
                    )) {
                        ForEach([17, 18, 19, 20, 21], id: \.self) { hour in
                            Text("\(hour):00").tag(hour)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(BotComic.ink)
                    Spacer()
                }
            }
        }
        .padding(16)
        .comicPanel()
        .comicSpacing()
    }

    // MARK: Insights

    private var insightsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Card use over time")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(BotComic.ink)
                Text("A quiet record of how many cards you load onto the day, day by day. No scores, no streaks.")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(BotComic.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }

            NavigationLink {
                TelemetryView().environmentObject(store)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "chart.bar")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(BotComic.ink)
                        .frame(width: 28, height: 28)
                        .background(BotComic.ink.opacity(0.10), in: Circle())
                    Text("See card use over time")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(BotComic.ink)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(BotComic.inkFaint)
                }
                .padding(14)
                .comicPanel(face: BotComic.paperHi, flat: true)
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .comicPanel()
        .comicSpacing()
    }

    // MARK: Art direction

    private var artDirectionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Art direction")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(BotComic.ink)
                Text("A trial changes the colours and small marks only. Nothing moves, and your day stays exactly where it was.")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(BotComic.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }

            ForEach(["Art packs", "Linework"], id: \.self) { family in
                VStack(alignment: .leading, spacing: 4) {
                    ComicKicker(text: family, color: BotComic.inkFaint)
                    Picker(family, selection: Binding(
                        get: { ComicArtStyle.selected(for: family) },
                        set: { store.setComicArtStyle($0) }
                    )) {
                        ForEach(ComicArtStyle.allCases.filter { $0.family == family }) { style in
                            Text(style.label).tag(style)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(BotComic.ink)
                    .accessibilityLabel("Art direction, \(family.lowercased())")

                    Text(ComicArtStyle.selected(for: family).note)
                        .font(.system(.caption2, design: .rounded))
                        .foregroundStyle(BotComic.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Divider().overlay(BotComic.rule)

            VStack(alignment: .leading, spacing: 6) {
                ComicKicker(text: "Preview", color: BotComic.inkFaint)
                HStack(spacing: 10) {
                    Text("On the table")
                        .font(.system(.caption2, design: .rounded).weight(.semibold))
                        .foregroundStyle(BotComic.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .comicPanel(face: BotComic.zone(.study).face)
                    Text("In the deck")
                        .font(.system(.caption2, design: .rounded).weight(.semibold))
                        .foregroundStyle(BotComic.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .comicPanel(face: BotComic.zone(.study).soft)
                }
                Text("Showing \(ComicArtStyle.current.label). Deck strips use the softer tone, so the change is quieter there.")
                    .font(.system(.caption2, design: .rounded))
                    .foregroundStyle(BotComic.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Reset

    private var resetSection: some View {
        ComicButton("Restore the gentle default board", systemImage: "arrow.counterclockwise") {
            store.resetBoard()
            Haptics.gentle()
        }
        .padding(.top, 4)
    }
}
