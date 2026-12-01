import XCTest
@testable import BackOnTrack

final class CompendiumTests: XCTestCase {
    private func date(hour: Int, minute: Int = 0) -> Date {
        var components = DateComponents()
        components.year = 2026
        components.month = 11
        components.day = 28
        components.hour = hour
        components.minute = minute
        return Calendar.current.date(from: components)!
    }

    private func card(_ kind: CardKind) -> DayCard {
        DayCard(kind: kind)
    }

    // MARK: Board

    func testDefaultBoardHasOnlyTheEssentials() {
        let c = CompendiumSettings.default
        XCTAssertEqual(c.board.slots, ["morning", "anchors"])
        XCTAssertEqual(c.board.chosenCount, 0)
        XCTAssertEqual(Set(c.board.deck), Set(CardKind.allCases.map(\.rawValue)).subtracting(["morning", "anchors"]))
        XCTAssertEqual(c.cards.count, CardKind.allCases.count)
    }

    func testBoardNeverHoldsMoreThanFiveCards() {
        let board = DayBoard(slots: ["a", "b", "c", "d", "e", "f", "g"], deck: [])
        XCTAssertEqual(board.slots.count, DayBoard.maxSlots)
    }

    func testEssentialsDoNotCountTowardsTheChosenBudget() {
        let c = CompendiumSettings.default
        XCTAssertEqual(c.board.chosenCount, 0)
        XCTAssertEqual(DayBoard.maxChosen, 3)
        XCTAssertTrue(Set(c.board.slots.prefix(2)).isSuperset(of: ["morning", "anchors"]))
    }

    func testSleepDayBelongsToPreviousNightBeforeFour() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let afterMidnight = cal.date(from: DateComponents(year: 2026, month: 11, day: 29, hour: 1, minute: 30))!
        XCTAssertEqual(sleepDayKey(for: afterMidnight, calendar: cal), "2026-11-28")

        let evening = cal.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 23, minute: 10))!
        XCTAssertEqual(sleepDayKey(for: evening, calendar: cal), "2026-11-28")

        let morning = cal.date(from: DateComponents(year: 2026, month: 11, day: 29, hour: 7, minute: 0))!
        XCTAssertEqual(sleepDayKey(for: morning, calendar: cal), "2026-11-29")
    }

    func testCommunicationsHasDailyPresetPrompts() {
        var state = AppState()
        SeedData.apply(to: &state)
        let tasks = state.settings.lists.zones["communications"] ?? []
        XCTAssertEqual(tasks.map(\.text), ["Message one person", "Email one person", "Get back to a message"])
        XCTAssertEqual(Set(tasks.map(\.id)), ["c_message", "c_email", "c_reply"])
    }

    func testUrgeCheckIsOnByDefault() {
        XCTAssertTrue(ModeState().askUrgeFirst)
        let decoded = try? JSONDecoder().decode(ModeState.self, from: Data("{}".utf8))
        XCTAssertTrue(decoded?.askUrgeFirst ?? false)
    }

    func testMorningAndAnchorsAreTheOnlyEssentials() {
        XCTAssertEqual(CardKind.allCases.filter(\.isEssential), [.morning, .anchors])
    }

    func testEssentialDragIsOffByDefault() {
        XCTAssertFalse(ModeState().allowEssentialDrag)
        let decoded = try? JSONDecoder().decode(ModeState.self, from: Data("{}".utf8))
        XCTAssertFalse(decoded?.allowEssentialDrag ?? true)
    }

    func testCompendiumModePreferencesSurviveMerge() throws {
        var local = AppState()
        var comp = CompendiumSettings.default
        comp.mode.deckStyle = "portrait"
        comp.mode.askUrgeFirst = false
        comp.mode.allowEssentialDrag = true
        local.settings.compendium = comp
        local.settings.updatedAt = 200

        var remote = AppState()
        remote.settings.compendium = .default
        remote.settings.updatedAt = 100

        let merged = StateMerge.merge(local: local, remote: remote)
        XCTAssertEqual(merged.settings.compendium?.mode.deckStyle, "portrait")
        XCTAssertFalse(merged.settings.compendium?.mode.askUrgeFirst ?? true)
        XCTAssertTrue(merged.settings.compendium?.mode.allowEssentialDrag ?? false)
    }

    func testCompendiumModeDecodeDefaults() throws {
        let decoded = try JSONDecoder().decode(CompendiumSettings.self, from: Data("{\"cards\":[],\"board\":{\"slots\":[],\"deck\":[]}}".utf8))
        XCTAssertEqual(decoded.mode.deckStyle, "compact")
        XCTAssertTrue(decoded.mode.askUrgeFirst)
        XCTAssertFalse(decoded.mode.allowEssentialDrag)
    }

    func testArtStylesProduceDistinctPalettes() {
        let riso = BotComic.zone(.morning, style: .riso)
        let city = BotComic.zone(.morning, style: .city)
        let plush = BotComic.zone(.morning, style: .plush)
        let supplement = BotComic.zone(.morning, style: .supplement)
        let dominoes = BotComic.zone(.morning, style: .dominoes)
        let almanac = BotComic.zone(.morning, style: .almanac)

        let faces = [riso, city, plush, supplement, dominoes, almanac].map(\.face)
        XCTAssertEqual(Set(faces.map { String(describing: $0) }).count, 6,
                       "Every art pack should give the Morning zone a distinct face")
    }

    func testEveryCardKindHasAnArtStylePalette() {
        for kind in CardKind.allCases {
            for style in ComicArtStyle.allCases {
                let palette = BotComic.zone(kind, style: style)
                XCTAssertNotNil(palette.face)
                XCTAssertNotNil(palette.deep)
                XCTAssertNotNil(palette.soft)
            }
        }
    }

    func testCommunicationsDefaultsToTimer() {
        XCTAssertEqual(card(.communications).progressMode, .timer)
        XCTAssertEqual(card(.focus).progressMode, .timer)
        XCTAssertEqual(card(.morning).progressMode, .tasks)
        XCTAssertEqual(card(.freeTime).progressMode, .manual)
        XCTAssertEqual(card(.addiction).progressMode, .bank)
    }

    func testBankCardDrainsAndRollsOver() {
        let full = CompendiumEngine.progress(
            for: card(.addiction), tasks: [], checks: [:], timer: nil,
            bankedMinutes: 30, dailyAllowance: 30
        )
        XCTAssertEqual(full.remaining, 1, accuracy: 0.0001)
        XCTAssertFalse(full.isComplete)

        let spent = CompendiumEngine.progress(
            for: card(.addiction), tasks: [], checks: [:], timer: nil,
            bankedMinutes: 10, dailyAllowance: 30
        )
        XCTAssertEqual(spent.remaining, 1.0 / 3.0, accuracy: 0.0001)

        // Rolled-over minutes can put a card above a full day; never over 1.
        let rolled = CompendiumEngine.progress(
            for: card(.addiction), tasks: [], checks: [:], timer: nil,
            bankedMinutes: 75, dailyAllowance: 30
        )
        XCTAssertEqual(rolled.remaining, 1, accuracy: 0.0001)

        let empty = CompendiumEngine.progress(
            for: card(.addiction), tasks: [], checks: [:], timer: nil,
            bankedMinutes: 0, dailyAllowance: 30
        )
        XCTAssertTrue(empty.isComplete)
    }

    func testAnyCardCanSwitchBetweenTimerAndTasks() throws {
        var state = AppState()
        let c = state.settings.compendium ?? .default
        XCTAssertEqual(c.card("communications")?.progressMode, .timer)

        // Decode a state where Communications was switched back to tasks.
        let json = """
        { "settings": { "compendium": { "cards": [
          { "id": "communications", "kind": "communications", "progressMode": "tasks" }
        ], "board": { "slots": ["communications"], "deck": [] } } }, "days": {} }
        """
        let decoded = try JSONDecoder().decode(AppState.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.settings.compendium?.card("communications")?.progressMode, .tasks)
        XCTAssertEqual(decoded.settings.compendium?.board.slots, ["communications"])
    }

    // MARK: Progress

    func testTaskProgressCountsCheckedTasks() {
        let tasks = [
            ListItem(id: "t1", text: "One"),
            ListItem(id: "t2", text: "Two"),
            ListItem(id: "t3", text: "Three"),
            ListItem(id: "t4", text: "Four")
        ]
        let progress = CompendiumEngine.progress(
            for: card(.morning),
            tasks: tasks,
            checks: ["t1": true, "t3": true],
            timer: nil
        )
        XCTAssertEqual(progress.total, 4)
        XCTAssertEqual(progress.done, 2)
        XCTAssertEqual(progress.remaining, 0.5, accuracy: 0.0001)
        XCTAssertEqual(progress.waterLevel, 0.5, accuracy: 0.0001)
        XCTAssertFalse(progress.isComplete)
        XCTAssertFalse(progress.isEmpty)
    }

    func testEmptyZoneIsNotTreatedAsComplete() {
        let progress = CompendiumEngine.progress(for: card(.study), tasks: [], checks: [:], timer: nil)
        XCTAssertTrue(progress.isEmpty)
        XCTAssertFalse(progress.isComplete)
        XCTAssertEqual(progress.remaining, 1, accuracy: 0.0001)
    }

    func testAllTasksDoneCompletesTheZone() {
        let tasks = [ListItem(id: "t1", text: "One")]
        let progress = CompendiumEngine.progress(for: card(.anchors), tasks: tasks, checks: ["t1": true], timer: nil)
        XCTAssertTrue(progress.isComplete)
        XCTAssertEqual(progress.waterLevel, 1, accuracy: 0.0001)
    }

    func testTimerProgressDrainsAndNeverGoesNegative() {
        let start = date(hour: 9)
        let timer = ZoneTimer(
            plannedSeconds: 600,
            accumulated: 0,
            startedAt: start.timeIntervalSince1970,
            day: dayKey(start)
        )
        let halfway = CompendiumEngine.progress(
            for: card(.focus),
            tasks: [],
            checks: [:],
            timer: timer,
            now: start.addingTimeInterval(300)
        )
        XCTAssertEqual(halfway.remaining, 0.5, accuracy: 0.0001)

        let overdue = CompendiumEngine.progress(
            for: card(.focus),
            tasks: [],
            checks: [:],
            timer: timer,
            now: start.addingTimeInterval(9999)
        )
        XCTAssertEqual(overdue.remaining, 0, accuracy: 0.0001)
        XCTAssertTrue(overdue.isComplete)
    }

    func testManualZoneCompletesOnlyWhenMarked() {
        let open = CompendiumEngine.progress(for: card(.freeTime), tasks: [], checks: [:], timer: nil)
        XCTAssertEqual(open.remaining, 1, accuracy: 0.0001)
        let done = CompendiumEngine.progress(
            for: card(.freeTime),
            tasks: [],
            checks: [:],
            timer: ZoneTimer(day: dayKey(), done: true)
        )
        XCTAssertTrue(done.isComplete)
    }

    // MARK: Display order

    func testSinkingIsOffByDefault() {
        let c = CompendiumSettings.default
        XCTAssertFalse(c.board.sinkCompleted)
    }

    func testCompletedCardsSinkOnlyWhenEnabled() {
        let c = CompendiumSettings.default
        var progress: [String: CardProgress] = [:]
        for card in c.cards { progress[card.id] = .full }
        progress["morning"] = CardProgress(total: 1, done: 1, remaining: 0, isEmpty: false, isComplete: true)

        let stable = CompendiumEngine.displayOrder(cards: c.cards, board: c.board, progress: progress)
        XCTAssertEqual(stable.first?.id, "morning")

        var sinking = c.board
        sinking.sinkCompleted = true
        let sunk = CompendiumEngine.displayOrder(cards: c.cards, board: sinking, progress: progress)
        XCTAssertEqual(sunk.last?.id, "morning")
        // The stored layout is untouched.
        XCTAssertEqual(c.board.slots.first, "morning")
    }

    // MARK: Evening mode

    func testWindDownStartsAtSix() {
        let mode = ModeState()
        XCTAssertEqual(CompendiumEngine.effectiveMode(mode, now: date(hour: 17, minute: 59)), .day)
        XCTAssertEqual(CompendiumEngine.effectiveMode(mode, now: date(hour: 18)), .windDown)
        XCTAssertEqual(CompendiumEngine.effectiveMode(mode, now: date(hour: 23)), .windDown)
        XCTAssertEqual(CompendiumEngine.effectiveMode(mode, now: date(hour: 4)), .windDown)
        XCTAssertEqual(CompendiumEngine.effectiveMode(mode, now: date(hour: 8)), .day)
    }

    func testOverrideHoldsForTheRestOfTheDay() {
        var mode = ModeState()
        mode.overrideDay = dayKey(date(hour: 19))
        mode.overrideMode = .day
        XCTAssertEqual(CompendiumEngine.effectiveMode(mode, now: date(hour: 20)), .day)

        mode.overrideDay = dayKey(date(hour: 20).addingTimeInterval(-86_400))
        XCTAssertEqual(CompendiumEngine.effectiveMode(mode, now: date(hour: 20)), .windDown)
    }

    func testAutoWindDownCanBeTurnedOff() {
        var mode = ModeState()
        mode.autoEnabled = false
        XCTAssertEqual(CompendiumEngine.effectiveMode(mode, now: date(hour: 21)), .day)
    }

    // MARK: Decoding and merging

    func testOldStateWithoutCompendiumStillDecodes() throws {
        let json = """
        { "settings": { "targetBed": "22:30", "updatedAt": 1 }, "days": {} }
        """
        let state = try JSONDecoder().decode(AppState.self, from: Data(json.utf8))
        XCTAssertNil(state.settings.compendium)
        XCTAssertTrue(state.settings.lists.zones.isEmpty)
    }

    func testCompendiumSurvivesMergeWhenTheOtherSideHasNone() {
        var local = AppState()
        local.settings.compendium = .default
        var remote = AppState()
        remote.settings.updatedAt = 10

        let merged = StateMerge.merge(local: local, remote: remote)
        XCTAssertNotNil(merged.settings.compendium)
        XCTAssertEqual(merged.settings.compendium?.board.slots, CompendiumSettings.default.board.slots)
    }

    func testZoneTasksAreUnionedById() {
        var local = AppState()
        local.settings.lists.zones["study"] = [ListItem(id: "s1", text: "Read a page")]
        var remote = AppState()
        remote.settings.lists.zones["study"] = [ListItem(id: "s2", text: "Watch one talk")]
        remote.settings.updatedAt = 5

        let merged = StateMerge.merge(local: local, remote: remote)
        let ids = Set((merged.settings.lists.zones["study"] ?? []).map(\.id))
        XCTAssertEqual(ids, ["s1", "s2"])
    }

    func testCompendiumRoundTrips() throws {
        var state = AppState()
        state.settings.compendium = .default
        let data = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(AppState.self, from: data)
        XCTAssertEqual(decoded.settings.compendium?.board.slots, CompendiumSettings.default.board.slots)
        XCTAssertEqual(decoded.settings.compendium?.cards.count, CardKind.allCases.count)
    }

    func testCardSettingsSurviveBoardAndDeckMoves() throws {
        var state = AppState()
        var compendium = CompendiumSettings.default
        let original = try XCTUnwrap(compendium.cards.first(where: { $0.kind == .study }))
        var modified = original
        modified.progressMode = .timer
        modified.plannedMinutes = 45
        modified.pinned = false
        if let index = compendium.cards.firstIndex(where: { $0.id == original.id }) {
            compendium.cards[index] = modified
        }
        compendium.timers[original.id] = ZoneTimer(
            plannedSeconds: 45 * 60, day: dayKey(), done: false
        )
        state.settings.compendium = compendium

        // Simulate a board -> deck -> board round trip at the data layer.
        compendium.board.slots.removeAll { $0 == original.id }
        if !compendium.board.deck.contains(original.id) {
            compendium.board.deck.append(original.id)
        }
        compendium.board.deck.removeAll { $0 == original.id }
        compendium.board.slots.insert(original.id, at: 0)

        let data = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(AppState.self, from: data)
        let restored = try XCTUnwrap(decoded.settings.compendium?.cards.first(where: { $0.id == original.id }))
        XCTAssertEqual(restored.progressMode, .timer)
        XCTAssertEqual(restored.plannedMinutes, 45)
        XCTAssertFalse(restored.pinned)
        XCTAssertNotNil(decoded.settings.compendium?.timers[original.id])
        XCTAssertEqual(decoded.settings.compendium?.timers[original.id]?.plannedSeconds, 45 * 60)
    }
}
