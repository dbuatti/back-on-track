import Foundation

/// The day compendium: at most five cards, each one a colour-coded zone.
/// Wind down is not a card — it is a whole-app mode (`AppMode`).
enum CardKind: String, Codable, CaseIterable, Hashable, Identifiable {
    case morning
    case anchors
    case focus
    case communications
    case addiction
    case study
    case recreation
    case housework
    case freeTime

    var id: String { rawValue }

    /// Essentials are on the board by default. They can still be moved to the
    /// deck in Settings; nothing they hold is ever deleted.
    var isEssential: Bool { self == .morning || self == .anchors }

    var defaultTitle: String {
        switch self {
        case .morning: return "Morning"
        case .anchors: return "Daily anchors"
        case .focus: return "Focus"
        case .communications: return "Communications"
        case .addiction: return "Time"
        case .study: return "Study"
        case .recreation: return "Recreation"
        case .housework: return "Housework"
        case .freeTime: return "Free time"
        }
    }

    var systemImage: String {
        switch self {
        case .morning: return "sun.max"
        case .anchors: return "leaf"
        case .focus: return "target"
        case .communications: return "bubble.left.and.bubble.right"
        case .addiction: return "hourglass"
        case .study: return "book.closed"
        case .recreation: return "puzzlepiece"
        case .housework: return "house"
        case .freeTime: return "sparkles"
        }
    }

    var emoji: String {
        switch self {
        case .morning: return "🌅"
        case .anchors: return "🌿"
        case .focus: return "🎯"
        case .communications: return "💬"
        case .addiction: return "⏳"
        case .study: return "📖"
        case .recreation: return "🎲"
        case .housework: return "🧹"
        case .freeTime: return "✨"
        }
    }

    var defaultProgress: ProgressMode {
        switch self {
        case .focus, .communications: return .timer
        case .addiction: return .bank
        case .freeTime: return .manual
        default: return .tasks
        }
    }

    /// A short line under the title. Never a count, never a target.
    var blurb: String {
        switch self {
        case .morning: return "The first small things."
        case .anchors: return "What keeps the day steady."
        case .focus: return "One stretch on the thing that matters."
        case .communications: return "People, messages, a reply or two."
        case .addiction: return "Your gentle allowance. Unused time rolls over."
        case .study: return "A little learning, if there's room."
        case .recreation: return "Something for the fun of it."
        case .housework: return "A corner of the place."
        case .freeTime: return "Nothing in particular. That's allowed."
        }
    }
}

enum ProgressMode: String, Codable, Hashable {
    case tasks
    case timer
    case manual
    /// The daily allowance that rolls over — backed by the Time bank.
    case bank
}

struct DayCard: Codable, Identifiable, Hashable {
    var id: String
    var kind: CardKind
    var title: String
    var progressMode: ProgressMode
    var enabled: Bool
    var pinned: Bool
    var plannedMinutes: Double
    var createdAt: Double

    init(
        kind: CardKind,
        title: String? = nil,
        progressMode: ProgressMode? = nil,
        enabled: Bool = true,
        pinned: Bool? = nil,
        plannedMinutes: Double = 25,
        createdAt: Double = 0
    ) {
        self.id = kind.rawValue
        self.kind = kind
        self.title = title ?? kind.defaultTitle
        self.progressMode = progressMode ?? kind.defaultProgress
        self.enabled = enabled
        self.pinned = pinned ?? kind.isEssential
        self.plannedMinutes = plannedMinutes
        self.createdAt = createdAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let rawKind = try c.decodeIfPresent(String.self, forKey: .kind) ?? CardKind.freeTime.rawValue
        let kind = CardKind(rawValue: rawKind) ?? .freeTime
        self.kind = kind
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? kind.rawValue
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? kind.defaultTitle
        let rawMode = try c.decodeIfPresent(String.self, forKey: .progressMode) ?? kind.defaultProgress.rawValue
        progressMode = ProgressMode(rawValue: rawMode) ?? kind.defaultProgress
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        pinned = try c.decodeIfPresent(Bool.self, forKey: .pinned) ?? kind.isEssential
        plannedMinutes = try c.decodeIfPresent(Double.self, forKey: .plannedMinutes) ?? 25
        createdAt = try c.decodeIfPresent(Double.self, forKey: .createdAt) ?? 0
    }
}

struct DayBoard: Codable, Hashable {
    /// Essentials (Morning + Daily anchors) are always on the board. The user
    /// chooses up to three more cards during the day.
    static let maxChosen = 3
    static let maxSlots = 5

    /// Up to three optional cards; the two essentials do not count.
    var chosenCount: Int {
        slots.filter { CardKind(rawValue: $0)?.isEssential != true }.count
    }

    /// Card ids in visual order. Authoritative: nothing reorders this on its own.
    var slots: [String]
    /// Card ids waiting in the deck tray.
    var deck: [String]
    /// Optional: completed cards appear at the bottom. Derived only, never written to `slots`.
    var sinkCompleted: Bool
    var lastManuallyReorderedAt: Double

    init(slots: [String], deck: [String], sinkCompleted: Bool = false, lastManuallyReorderedAt: Double = 0) {
        self.slots = Array(slots.prefix(DayBoard.maxSlots))
        self.deck = deck
        self.sinkCompleted = sinkCompleted
        self.lastManuallyReorderedAt = lastManuallyReorderedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        slots = Array((try c.decodeIfPresent([String].self, forKey: .slots) ?? []).prefix(DayBoard.maxSlots))
        deck = try c.decodeIfPresent([String].self, forKey: .deck) ?? []
        sinkCompleted = try c.decodeIfPresent(Bool.self, forKey: .sinkCompleted) ?? false
        lastManuallyReorderedAt = try c.decodeIfPresent(Double.self, forKey: .lastManuallyReorderedAt) ?? 0
    }
}

enum AppMode: String, Codable, Hashable {
    case day
    case windDown
}

struct ModeState: Codable, Hashable {
    var autoAtHour: Int
    var endAtHour: Int
    var autoEnabled: Bool
    /// A deliberate one-day choice, e.g. "stay in the day" or "wind down now".
    var overrideDay: String
    var overrideMode: AppMode
    /// Off by default: Morning and Daily anchors cannot be dragged out until
    /// the user deliberately unlocks them in Settings.
    var allowEssentialDrag: Bool
    /// Ask a quiet question before spending Time on the pull.
    var askUrgeFirst: Bool
    /// How the deck is shown: compact strips (default) or full portrait cards.
    var deckStyle: String

    init(autoAtHour: Int = 18, endAtHour: Int = 5, autoEnabled: Bool = true, overrideDay: String = "", overrideMode: AppMode = .day, allowEssentialDrag: Bool = false, askUrgeFirst: Bool = true, deckStyle: String = "compact") {
        self.autoAtHour = autoAtHour
        self.endAtHour = endAtHour
        self.autoEnabled = autoEnabled
        self.overrideDay = overrideDay
        self.overrideMode = overrideMode
        self.allowEssentialDrag = allowEssentialDrag
        self.askUrgeFirst = askUrgeFirst
        self.deckStyle = deckStyle
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        autoAtHour = try c.decodeIfPresent(Int.self, forKey: .autoAtHour) ?? 18
        endAtHour = try c.decodeIfPresent(Int.self, forKey: .endAtHour) ?? 5
        autoEnabled = try c.decodeIfPresent(Bool.self, forKey: .autoEnabled) ?? true
        overrideDay = try c.decodeIfPresent(String.self, forKey: .overrideDay) ?? ""
        let raw = try c.decodeIfPresent(String.self, forKey: .overrideMode) ?? AppMode.day.rawValue
        overrideMode = AppMode(rawValue: raw) ?? .day
        allowEssentialDrag = try c.decodeIfPresent(Bool.self, forKey: .allowEssentialDrag) ?? false
        askUrgeFirst = try c.decodeIfPresent(Bool.self, forKey: .askUrgeFirst) ?? true
        deckStyle = try c.decodeIfPresent(String.self, forKey: .deckStyle) ?? "compact"
    }
}

/// A timer belongs to one card and one day. It never touches the Time bank.
struct ZoneTimer: Codable, Hashable {
    var plannedSeconds: Double
    var accumulated: Double
    var startedAt: Double?
    var day: String
    var done: Bool

    init(plannedSeconds: Double = 1500, accumulated: Double = 0, startedAt: Double? = nil, day: String = "", done: Bool = false) {
        self.plannedSeconds = plannedSeconds
        self.accumulated = accumulated
        self.startedAt = startedAt
        self.day = day
        self.done = done
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        plannedSeconds = try c.decodeIfPresent(Double.self, forKey: .plannedSeconds) ?? 1500
        accumulated = try c.decodeIfPresent(Double.self, forKey: .accumulated) ?? 0
        startedAt = try c.decodeIfPresent(Double.self, forKey: .startedAt)
        day = try c.decodeIfPresent(String.self, forKey: .day) ?? ""
        done = try c.decodeIfPresent(Bool.self, forKey: .done) ?? false
    }
}

struct CompendiumSettings: Codable, Hashable {
    var cards: [DayCard]
    var board: DayBoard
    var mode: ModeState
    var timers: [String: ZoneTimer]

    init(cards: [DayCard], board: DayBoard, mode: ModeState = ModeState(), timers: [String: ZoneTimer] = [:]) {
        self.cards = cards
        self.board = board
        self.mode = mode
        self.timers = timers
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let decoded = try c.decodeIfPresent([DayCard].self, forKey: .cards) ?? []
        cards = decoded.isEmpty ? CompendiumSettings.default.cards : decoded
        board = try c.decodeIfPresent(DayBoard.self, forKey: .board) ?? CompendiumSettings.default.board
        mode = try c.decodeIfPresent(ModeState.self, forKey: .mode) ?? ModeState()
        timers = try c.decodeIfPresent([String: ZoneTimer].self, forKey: .timers) ?? [:]
    }

    /// Morning and Daily anchors are always there. Everything else waits in
    /// the deck: the user loads in up to three cards as the day asks for them.
    static let `default`: CompendiumSettings = {
        let onBoard: [CardKind] = [.morning, .anchors]
        let cards = CardKind.allCases.map { kind in
            DayCard(kind: kind, enabled: onBoard.contains(kind))
        }
        let board = DayBoard(
            slots: onBoard.map(\.rawValue),
            deck: CardKind.allCases.filter { !onBoard.contains($0) }.map(\.rawValue)
        )
        return CompendiumSettings(cards: cards, board: board)
    }()

    func card(_ id: String) -> DayCard? { cards.first(where: { $0.id == id }) }

    var boardCards: [DayCard] {
        board.slots.compactMap { card($0) }
    }

    var deckCards: [DayCard] {
        board.deck.compactMap { card($0) }
    }
}

// MARK: - Derived state

struct CardProgress: Hashable {
    var total: Int
    var done: Int
    /// 1 = nothing done, 0 = complete.
    var remaining: Double
    var isEmpty: Bool
    var isComplete: Bool
    /// How much darker colour has risen from the bottom of the zone.
    var waterLevel: Double { max(0, min(1, 1 - remaining)) }

    static let full = CardProgress(total: 0, done: 0, remaining: 1, isEmpty: true, isComplete: false)
}

enum CompendiumEngine {
    static func progress(
        for card: DayCard,
        tasks: [ListItem],
        checks: [String: Bool],
        timer: ZoneTimer?,
        bankedMinutes: Double? = nil,
        dailyAllowance: Double? = nil,
        now: Date = Date()
    ) -> CardProgress {
        switch card.progressMode {
        case .tasks:
            let total = tasks.count
            let done = tasks.filter { checks[$0.id] == true }.count
            guard total > 0 else { return .full }
            let remaining = max(0, 1 - Double(done) / Double(total))
            return CardProgress(total: total, done: done, remaining: remaining, isEmpty: false, isComplete: done >= total)

        case .timer:
            let planned = max(60, timer?.plannedSeconds ?? card.plannedMinutes * 60)
            let elapsed = elapsedSeconds(timer, now: now)
            let remaining = max(0, min(1, 1 - elapsed / planned))
            let done = timer?.done ?? false
            return CardProgress(total: 0, done: 0, remaining: done ? 0 : remaining, isEmpty: false, isComplete: done || remaining <= 0.0001)

        case .manual:
            let done = timer?.done ?? false
            return CardProgress(total: 0, done: done ? 1 : 0, remaining: done ? 0 : 1, isEmpty: false, isComplete: done)

        case .bank:
            // The card's colour is the available allowance. A fresh 30-minute
            // day is full; spending drains it; unused minutes roll over.
            let available = bankedMinutes ?? 30
            let daily = max(1, dailyAllowance ?? 30)
            let remaining = min(1, max(0, available / daily))
            return CardProgress(total: Int(daily), done: 0, remaining: remaining, isEmpty: false, isComplete: available <= 0.001)
        }
    }

    static func elapsedSeconds(_ timer: ZoneTimer?, now: Date = Date()) -> Double {
        guard let timer else { return 0 }
        var elapsed = timer.accumulated
        if let startedAt = timer.startedAt {
            elapsed += max(0, now.timeIntervalSince1970 - startedAt)
        }
        return elapsed
    }

    static func remainingSeconds(_ timer: ZoneTimer?, now: Date = Date()) -> Double {
        guard let timer else { return 0 }
        return max(0, timer.plannedSeconds - elapsedSeconds(timer, now: now))
    }

    /// Stable display order. Completed cards sink only when the user asked for it,
    /// and only as a derived view — `board.slots` never changes.
    static func displayOrder(
        cards: [DayCard],
        board: DayBoard,
        progress: [String: CardProgress]
    ) -> [DayCard] {
        let ordered = board.slots.compactMap { id in cards.first(where: { $0.id == id }) }
        guard board.sinkCompleted else { return ordered }
        let open = ordered.filter { !(progress[$0.id]?.isComplete ?? false) }
        let done = ordered.filter { progress[$0.id]?.isComplete ?? false }
        return open + done
    }

    static func effectiveMode(_ mode: ModeState, now: Date = Date(), calendar: Calendar = .current) -> AppMode {
        let today = dayKey(now)
        if !mode.overrideDay.isEmpty, mode.overrideDay == today {
            return mode.overrideMode
        }
        guard mode.autoEnabled else { return .day }
        let hour = calendar.component(.hour, from: now)
        if hour >= mode.autoAtHour || hour < mode.endAtHour { return .windDown }
        return .day
    }
}

func dayKey(_ date: Date = Date()) -> String {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    return f.string(from: date)
}
