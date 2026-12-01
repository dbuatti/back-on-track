import Foundation

struct DayCompassUnderstanding {
    var weights: [String: Double]
    var suggestedLimit: Int
    var suggestedCardIds: [String]
}

enum DayCompassEngine {
    static func weights(for state: DayCompassState, personalization: Personalization?, boardCardIds: Set<String>, dismissedIds: Set<String>) -> [String: Double] {
        var w: [String: Double] = [:]
        func add(_ card: String, _ amount: Double) {
            w[card, default: 0] = min(1.0, w[card, default: 0] + amount)
        }
        switch state.answers["room"] {
        case "learn": add("study", 1.0)
        case "make": add("focus", 1.0)
        case "people": add("communications", 1.0)
        case "rest": add("freeTime", 1.0)
        case "move": add("anchors", 1.0)
        case "home": add("housework", 1.0)
        case "fun": add("recreation", 1.0)
        case "unsure": add("freeTime", 0.3)
        default: break
        }
        switch state.answers["wake"] {
        case "late": add("freeTime", 0.3)
        case "early": add("morning", 0.3)
        default: break
        }
        switch state.answers["steady"] {
        case "walk", "read": add("anchors", 0.8)
        case "quiet": add("freeTime", 0.8)
        case "people": add("communications", 0.8)
        default: break
        }
        switch state.answers["messages"] {
        case "set_time", "forget": add("communications", 0.9)
        case "unsure": add("communications", 0.3)
        default: break
        }
        switch state.answers["pull"] {
        case "yes_track": add("addiction", 0.9)
        case "unsure": add("addiction", 0.3)
        case "yes_no_track": add("freeTime", 0.2)
        default: break
        }
        if let p = personalization, p.focusArea != "none" {
            add("addiction", 0.7)
            if p.focusArea == "coding" || p.focusArea == "other" { add("focus", 0.4) }
        }
        if let supports = personalization?.supports {
            if supports.contains("movement") { add("anchors", 0.2) }
            if supports.contains("sleep") { add("morning", 0.2) }
            if supports.contains("evening") { add("recreation", 0.2) }
        }
        for id in dismissedIds { w.removeValue(forKey: id) }
        // filter out cards already on the board
        for id in boardCardIds { w.removeValue(forKey: id) }
        return w
    }

    static func suggestedLimit(for state: DayCompassState) -> Int {
        switch state.answers["table"] {
        case "few": return 2
        case "some": return 3
        case "full": return 4
        default: return 3
        }
    }

    static func understand(state: DayCompassState, personalization: Personalization?, boardCardIds: Set<String>) -> DayCompassUnderstanding {
        let dismissed = Set(state.decisions.filter { $0.status == "dismissed" }.map { $0.id })
        let w = weights(for: state, personalization: personalization, boardCardIds: boardCardIds, dismissedIds: dismissed)
        let cap = suggestedLimit(for: state)
        let sorted = w.sorted {
            if $0.value != $1.value { return $0.value > $1.value }
            return $0.key < $1.key
        }.map(\.key)
        let filtered = sorted.filter { id in
            if id == "morning" || id == "anchors" {
                return (w[id] ?? 0) >= 0.8
            }
            return true
        }
        return DayCompassUnderstanding(weights: w, suggestedLimit: cap, suggestedCardIds: Array(filtered.prefix(cap)))
    }
}
