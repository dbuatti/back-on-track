import Foundation

/// Store mutations for the day compendium. Kept apart from `AppStore.swift` so
/// the existing Home/Time/Shelves code stays untouched and easy to diff.
extension AppStore {
    func displayTitle(for card: DayCard) -> String {
        guard card.kind == .addiction else { return card.title }
        let label = state.settings.personalization?.focusLabel ?? ""
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || trimmed == "a gentle pause" ? "Time with the thing" : "Time with \(trimmed)"
    }

    var compendium: CompendiumSettings { state.settings.compendium ?? .default }

    var appMode: AppMode { CompendiumEngine.effectiveMode(compendium.mode) }

    // MARK: Reading

    func zoneTasks(for card: DayCard) -> [ListItem] {
        switch card.kind {
        case .morning: return state.settings.lists.morning
        case .anchors: return state.settings.lists.anchors
        default: return state.settings.lists.zones[card.id] ?? []
        }
    }

    func progress(for card: DayCard, now: Date = Date()) -> CardProgress {
        let ct = state.settings.cozyTimer ?? CozyTimerState()
        return CompendiumEngine.progress(
            for: card,
            tasks: zoneTasks(for: card),
            checks: state.days[todayKey()]?.checks ?? [:],
            timer: compendium.timers[card.id],
            bankedMinutes: ct.bankedMinutes,
            dailyAllowance: ct.dailyMinutes,
            now: now
        )
    }

    func displayOrder(now: Date = Date()) -> [DayCard] {
        let c = compendium
        var states: [String: CardProgress] = [:]
        for card in c.cards { states[card.id] = progress(for: card, now: now) }
        return CompendiumEngine.displayOrder(cards: c.cards, board: c.board, progress: states)
    }

    /// The two essentials never consume the budget; up to three chosen cards.
    var canAddCard: Bool { compendium.board.chosenCount < DayBoard.maxChosen }

    // MARK: Layout

    /// Puts a card on the board at `index`. When the board is full the card
    /// already there moves to the deck — nothing is lost, and it is undoable
    /// by placing it back.
    @discardableResult
    func placeCard(_ id: String, at index: Int) -> Bool {
        var placed = false
        updateCompendium { c in
            guard c.cards.contains(where: { $0.id == id }) else { return }
            let isEssential = CardKind(rawValue: id)?.isEssential == true
            if !isEssential && c.board.slots.contains(id) { return } // already chosen
            if !isEssential && c.board.chosenCount >= DayBoard.maxChosen { return }

            c.board.deck.removeAll { $0 == id }
            var slots = c.board.slots.filter { $0 != id }
            let target = min(max(index, 0), slots.count)
            slots.insert(id, at: min(target, slots.count))
            c.board.slots = slots
            c.board.lastManuallyReorderedAt = Date().timeIntervalSince1970
            if let idx = c.cards.firstIndex(where: { $0.id == id }) { c.cards[idx].enabled = true }
            placed = true
        }
        if placed { TelemetryManager.shared.noteCardPlaced() }
        return placed
    }

    func moveCardToDeck(_ id: String) {
        updateCompendium { c in
            c.board.slots.removeAll { $0 == id }
            if !c.board.deck.contains(id) { c.board.deck.append(id) }
            if let idx = c.cards.firstIndex(where: { $0.id == id }) { c.cards[idx].enabled = false }
            c.board.lastManuallyReorderedAt = Date().timeIntervalSince1970
        }
    }

    /// Drops `id` into the slot currently occupied by `otherID`, exchanging
    /// them. Used when a held card is dropped on an occupied board slot:
    /// the occupant goes back to the deck (or swaps in place if the held card
    /// is itself on the board). Returns false when the move is not allowed —
    /// e.g. moving a chosen card past the three-card budget.
    @discardableResult
    func swapCard(_ id: String, with otherID: String) -> Bool {
        var swapped = false
        updateCompendium { c in
            guard c.cards.contains(where: { $0.id == id }),
                  let otherIndex = c.board.slots.firstIndex(of: otherID) else { return }
            let heldIsOnBoard = c.board.slots.contains(id)
            let heldIsEssential = CardKind(rawValue: id)?.isEssential == true
            let otherIsEssential = CardKind(rawValue: otherID)?.isEssential == true

            // Essentials keep their protected status; they can be swapped
            // position with each other but a chosen card cannot displace one.
            if heldIsEssential != otherIsEssential {
                if heldIsEssential && !heldIsOnBoard {
                    // An essential being placed over a chosen card is fine —
                    // the chosen card goes to the deck.
                } else if !heldIsEssential && otherIsEssential {
                    return
                }
            }
            if !heldIsEssential && !heldIsOnBoard && c.board.chosenCount >= DayBoard.maxChosen {
                return
            }

            c.board.deck.removeAll { $0 == id }
            if heldIsOnBoard {
                guard let heldIndex = c.board.slots.firstIndex(of: id) else { return }
                c.board.slots[heldIndex] = otherID
                c.board.slots[otherIndex] = id
            } else {
                c.board.slots[otherIndex] = id
                if !c.board.deck.contains(otherID) { c.board.deck.append(otherID) }
            }
            if let idx = c.cards.firstIndex(where: { $0.id == id }) { c.cards[idx].enabled = true }
            if let idx = c.cards.firstIndex(where: { $0.id == otherID }) {
                c.cards[idx].enabled = c.board.slots.contains(otherID)
            }
            c.board.lastManuallyReorderedAt = Date().timeIntervalSince1970
            swapped = true
        }
        return swapped
    }

    func moveSlot(from: Int, to: Int) {
        updateCompendium { c in
            guard c.board.slots.indices.contains(from), from != to else { return }
            let id = c.board.slots.remove(at: from)
            let target = min(max(to, 0), c.board.slots.count)
            c.board.slots.insert(id, at: target)
            c.board.lastManuallyReorderedAt = Date().timeIntervalSince1970
        }
    }

    func setSinkCompleted(_ on: Bool) {
        updateCompendium { $0.board.sinkCompleted = on }
    }

    /// Art direction is a local preference, not synced data: a trial never
    /// rewrites the day record or another device's look. Each family keeps its
    /// own selection so both menus always show a real choice.
    func setComicArtStyle(_ style: ComicArtStyle) {
        guard ComicArtStyle.current != style else { return }
        ComicArtStyle.select(style)
        objectWillChange.send()
    }

    func resetBoard() {
        updateCompendium { c in
            let defaults = CompendiumSettings.default
            c.board = defaults.board
            for index in c.cards.indices {
                let id = c.cards[index].id
                c.cards[index].enabled = defaults.board.slots.contains(id)
            }
        }
    }

    // MARK: Zone tasks

    func addZoneTask(_ text: String, small: String, to card: DayCard) {
        let title = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        let trimmedSmall = small.trimmingCharacters(in: .whitespacesAndNewlines)
        let item = ListItem(
            id: "custom_\(UUID().uuidString.prefix(8))",
            text: title,
            note: nil,
            small: trimmedSmall.isEmpty ? "Just the smallest part." : trimmedSmall,
            url: nil
        )
        switch card.kind {
        case .morning:
            state.settings.lists.morning.append(item)
        case .anchors:
            state.settings.lists.anchors.append(item)
        default:
            var zones = state.settings.lists.zones
            zones[card.id, default: []].append(item)
            state.settings.lists.zones = zones
        }
        save()
    }

    /// Removing a task moves it to Keep close. It is never destroyed.
    func removeZoneTask(_ id: String, from card: DayCard) {
        let source = zoneTasks(for: card)
        guard let item = source.first(where: { $0.id == id }) else { return }

        var keepIndex = state.settings.shelves.firstIndex(where: { $0.id == "sh_keepclose" })
        if keepIndex == nil {
            state.settings.shelves.append(
                Shelf(id: "sh_keepclose", name: "Keep close", note: "Good for you, just not in the daily rhythm.", items: [], tone: "slate")
            )
            keepIndex = state.settings.shelves.count - 1
        }
        if let keepIndex {
            state.settings.shelves[keepIndex].items.append(
                ShelfItem(id: item.id, text: item.text, note: item.note, small: item.small)
            )
        }

        switch card.kind {
        case .morning:
            state.settings.lists.morning.removeAll { $0.id == id }
        case .anchors:
            state.settings.lists.anchors.removeAll { $0.id == id }
        default:
            var zones = state.settings.lists.zones
            zones[card.id]?.removeAll { $0.id == id }
            state.settings.lists.zones = zones
        }
        save()
    }

    func toggleZoneTask(_ id: String) {
        let today = todayKey()
        if state.days[today] == nil { state.days[today] = DayRecord.empty(today) }
        let newValue = !(state.days[today]?.checks[id] ?? false)
        state.days[today]?.checks[id] = newValue
        save()
    }

    // MARK: Timers (never shared with the Time bank)

    func timer(for cardId: String) -> ZoneTimer? {
        guard let timer = compendium.timers[cardId] else { return nil }
        return timer.day == todayKey() ? timer : nil
    }

    func startTimer(_ card: DayCard, now: Date = Date()) {
        updateCompendium { c in
            let today = dayKey(now)
            var t = c.timers[card.id] ?? ZoneTimer(plannedSeconds: card.plannedMinutes * 60, day: today)
            if t.day != today {
                t = ZoneTimer(plannedSeconds: t.plannedSeconds, day: today)
            }
            if t.startedAt == nil { t.startedAt = now.timeIntervalSince1970 }
            c.timers[card.id] = t
        }
    }

    func pauseTimer(_ card: DayCard, now: Date = Date()) {
        updateCompendium { c in
            guard var t = c.timers[card.id], let started = t.startedAt else { return }
            t.accumulated += max(0, now.timeIntervalSince1970 - started)
            t.startedAt = nil
            c.timers[card.id] = t
        }
    }

    /// "That's enough" — the card settles without a score.
    func finishTimer(_ card: DayCard) {
        updateCompendium { c in
            var t = c.timers[card.id] ?? ZoneTimer(plannedSeconds: card.plannedMinutes * 60, day: todayKey())
            t.done = true
            t.startedAt = nil
            c.timers[card.id] = t
        }
    }

    func resetTimer(_ card: DayCard) {
        updateCompendium { c in
            let planned = c.timers[card.id]?.plannedSeconds ?? card.plannedMinutes * 60
            c.timers[card.id] = ZoneTimer(plannedSeconds: planned, day: todayKey())
        }
    }

    func setTimerLength(_ card: DayCard, minutes: Double) {
        updateCompendium { c in
            var t = c.timers[card.id] ?? ZoneTimer(day: todayKey())
            t.plannedSeconds = max(60, minutes * 60)
            if t.startedAt == nil && t.accumulated == 0 { t.done = false }
            c.timers[card.id] = t
        }
    }

    // MARK: Evening mode

    func setModeOverride(_ mode: AppMode) {
        updateCompendium { c in
            c.mode.overrideDay = todayKey()
            c.mode.overrideMode = mode
        }
    }

    func clearModeOverride() {
        updateCompendium { $0.mode.overrideDay = "" }
    }

    func setAutoWindDown(_ on: Bool) {
        updateCompendium { $0.mode.autoEnabled = on }
    }

    func setAllowEssentialDrag(_ on: Bool) {
        updateCompendium { $0.mode.allowEssentialDrag = on }
    }

    func setAskUrgeFirst(_ on: Bool) {
        updateCompendium { $0.mode.askUrgeFirst = on }
    }

    func setDeckStyle(_ style: String) {
        updateCompendium { $0.mode.deckStyle = style }
    }

    /// Applies questionnaire suggestions by filling spare slots with the
    /// suggested kinds. Nothing is deleted; displaced cards return to the deck.
    func applyQuestionnaire(_ kinds: [CardKind]) {
        updateCompendium { c in
            let protected = c.cards.filter(\.kind.isEssential).map(\.id)
            var slots = c.board.slots.filter { protected.contains($0) }
            var chosen = 0
            var deck = c.board.deck

            for kind in kinds {
                guard chosen < DayBoard.maxChosen else { break }
                let id = kind.rawValue
                if slots.contains(id) { continue }
                if CardKind(rawValue: id)?.isEssential == true { continue }
                slots.append(id)
                chosen += 1
                deck.removeAll { $0 == id }
            }

            for id in c.board.slots where !slots.contains(id) && !protected.contains(id) {
                if !deck.contains(id) { deck.append(id) }
            }
            c.board.slots = slots
            c.board.deck = deck
            c.mode.allowEssentialDrag = false
        }
        UserDefaults.standard.set(true, forKey: "bot.questionnaireDone")
    }

    func setWindDownHour(_ hour: Int) {
        updateCompendium { $0.mode.autoAtHour = min(max(hour, 12), 23) }
    }

    // MARK: Card wording

    func renameCard(_ id: String, to title: String) {
        let value = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        updateCompendium { c in
            guard let idx = c.cards.firstIndex(where: { $0.id == id }) else { return }
            c.cards[idx].title = value
        }
    }

    /// Any card can be switched between a checklist and a timer. The stored
    /// tasks are kept when switching, so nothing is lost either way.
    func setCardProgressMode(_ id: String, mode: ProgressMode) {
        updateCompendium { c in
            guard let idx = c.cards.firstIndex(where: { $0.id == id }) else { return }
            c.cards[idx].progressMode = mode
        }
    }

    // MARK: Invariants

    private func updateCompendium(_ body: (inout CompendiumSettings) -> Void) {
        var c = state.settings.compendium ?? .default
        body(&c)

        c.board.slots = Array(c.board.slots.prefix(DayBoard.maxSlots))
        let known = Set(c.cards.map(\.id))
        c.board.slots = c.board.slots.filter { known.contains($0) }
        let onBoard = Set(c.board.slots)
        c.board.deck = c.board.deck.filter { known.contains($0) && !onBoard.contains($0) }
        for card in c.cards where !onBoard.contains(card.id) && !c.board.deck.contains(card.id) {
            c.board.deck.append(card.id)
        }

        state.settings.compendium = c
        save()
    }
}
