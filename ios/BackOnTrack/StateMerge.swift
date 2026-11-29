import Foundation

/// Safe, id-based union merge. Neither side's rows are silently dropped: a
/// device that added a task, mark or link offline keeps it after a pull.
enum StateMerge {
    static func merge(local: AppState, remote: AppState) -> AppState {
        var result = remote
        let a = local.settings
        let b = remote.settings
        let incomingWins = (b.updatedAt) > (a.updatedAt)

        // Days are keyed by date. Merge checks by task id; scalars prefer the
        // newer side but never overwrite a value with an empty one.
        for (key, day) in local.days {
            if var existing = result.days[key] {
                existing.checks = mergingChecks(a: existing.checks, b: day.checks)
                existing.intention = preferString(existing.intention, day.intention, incomingWins: incomingWins)
                existing.note = preferString(existing.note, day.note, incomingWins: incomingWins)
                existing.mood = prefer(existing.mood, day.mood, incomingWins: incomingWins)
                existing.bedTime = prefer(existing.bedTime, day.bedTime, incomingWins: incomingWins)
                existing.wakeTime = prefer(existing.wakeTime, day.wakeTime, incomingWins: incomingWins)
                existing.readingMinutes = existing.readingMinutes ?? day.readingMinutes
                existing.codingNextStep = prefer(existing.codingNextStep, day.codingNextStep, incomingWins: incomingWins)
                result.days[key] = existing
            } else {
                result.days[key] = day
            }
        }

        result.settings.lists.morning = union(a.lists.morning, b.lists.morning)
        result.settings.lists.anchors = union(a.lists.anchors, b.lists.anchors)
        result.settings.lists.instead = union(a.lists.instead, b.lists.instead)
        var zones = b.lists.zones
        for (key, items) in a.lists.zones {
            zones[key] = union(items, zones[key] ?? [])
        }
        result.settings.lists.zones = zones
        result.settings.compendium = mergeCompendium(a.compendium, b.compendium, incomingWins: incomingWins)
        result.settings.dayCompass = mergeDayCompass(a.dayCompass, b.dayCompass)
        result.settings.shelves = unionShelves(a.shelves, b.shelves)
        result.settings.loans = union(a.loans, b.loans)
        result.settings.myLinks = union(a.myLinks, b.myLinks)

        // Program marks are always a union; scalar fields prefer the newer
        // side, but an empty reflection never erases one already written.
        var program = b.program30
        program.done = program.done.merging(a.program30.done) { _, newer in newer }
        program.notes = program.notes.merging(a.program30.notes) { _, newer in newer }
        if program.reflection.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            program.reflection = a.program30.reflection
        }
        program.step = max(a.program30.step, b.program30.step)
        result.settings.program30 = program

        result.settings.cozyTimer = mergeCozy(a.cozyTimer, b.cozyTimer, incomingWins: incomingWins)
        result.settings.labItems = union(a.labItems ?? [], b.labItems ?? [])
        result.settings.updatedAt = max(a.updatedAt, b.updatedAt)
        return result
    }

    private static func prefer(_ a: String?, _ b: String?, incomingWins: Bool) -> String? {
        let first = incomingWins ? b : a
        let second = incomingWins ? a : b
        if let value = first, !value.isEmpty { return value }
        if let value = second, !value.isEmpty { return value }
        return first ?? second
    }

    private static func preferString(_ a: String, _ b: String, incomingWins: Bool) -> String {
        let first = incomingWins ? b : a
        let second = incomingWins ? a : b
        return first.isEmpty ? second : first
    }

    private static func mergingChecks(a: [String: Bool], b: [String: Bool]) -> [String: Bool] {
        var out = a
        for (key, value) in b where value { out[key] = true }
        return out
    }

    private static func union<T: Identifiable>(_ a: [T], _ b: [T]) -> [T] where T.ID: Hashable {
        var seen = Set<T.ID>()
        var out: [T] = []
        for item in b + a where !seen.contains(item.id) {
            seen.insert(item.id)
            out.append(item)
        }
        return out
    }

    private static func unionShelves(_ a: [Shelf], _ b: [Shelf]) -> [Shelf] {
        var out = b
        for shelf in a {
            if let idx = out.firstIndex(where: { $0.id == shelf.id }) {
                var items = out[idx].items
                let ids = Set(items.map(\.id))
                for item in shelf.items where !ids.contains(item.id) { items.append(item) }
                out[idx].items = items
            } else {
                out.append(shelf)
            }
        }
        return out
    }

    private static func mergeCozy(_ a: CozyTimerState?, _ b: CozyTimerState?, incomingWins: Bool) -> CozyTimerState? {
        guard var result = b ?? a else { return nil }
        if let a {
            result.dailyMinutes = incomingWins ? result.dailyMinutes : a.dailyMinutes
            result.bankedMinutes = max(a.bankedMinutes, result.bankedMinutes)
            result.custom = Array(Set(a.custom + result.custom))
        }
        return result
    }

    /// The compendium is iPhone-only for now, so it is merged conservatively:
    /// cards are unioned by id, and a device that never opened the new Home
    /// (`nil`) must not wipe a layout the other device already made.
    private static func mergeCompendium(_ a: CompendiumSettings?, _ b: CompendiumSettings?, incomingWins: Bool) -> CompendiumSettings? {
        guard let a else { return b }
        guard let b else { return a }
        let primary = incomingWins ? b : a
        let secondary = incomingWins ? a : b

        var result = primary
        var cards = primary.cards
        let ids = Set(cards.map(\.id))
        for card in secondary.cards where !ids.contains(card.id) { cards.append(card) }
        result.cards = cards

        if primary.board.slots.isEmpty {
            result.board = secondary.board
        } else {
            result.board = primary.board
        }
        result.board.slots = Array(result.board.slots.prefix(DayBoard.maxSlots))
        let onBoard = Set(result.board.slots)
        var deck = result.board.deck
        for id in secondary.board.deck where !deck.contains(id) && !onBoard.contains(id) {
            deck.append(id)
        }
        result.board.deck = deck

        var timers = primary.timers
        for (key, timer) in secondary.timers where timers[key] == nil {
            timers[key] = timer
        }
        result.timers = timers
        return result
    }

    static func mergeDayCompass(_ a: DayCompassState?, _ b: DayCompassState?) -> DayCompassState? {
        guard let a else { return b }
        guard let b else { return a }
        let bNewer = (b.completedAt ?? 0) >= (a.completedAt ?? 0)
        let newer = bNewer ? b : a
        let older = bNewer ? a : b
        var result = newer
        var byId: [String: DayCompassDecision] = [:]
        for d in older.decisions + newer.decisions {
            if let existing = byId[d.id] {
                if d.decidedAt > existing.decidedAt { byId[d.id] = d }
            } else {
                byId[d.id] = d
            }
        }
        result.decisions = Array(byId.values)
        result.completedAt = max(a.completedAt ?? 0, b.completedAt ?? 0)
        result.lastTriedAt = max(a.lastTriedAt ?? 0, b.lastTriedAt ?? 0)
        result.version = max(a.version, b.version)
        if result.answers.isEmpty { result.answers = older.answers }
        return result
    }
}
