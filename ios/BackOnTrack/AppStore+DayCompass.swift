import Foundation

extension AppStore {
    var dayCompass: DayCompassState {
        state.settings.dayCompass ?? DayCompassState()
    }

    var dayCompassCompletedToday: Bool {
        dayCompass.completedDay == dayKey()
    }

    func dayCompassUnderstanding() -> DayCompassUnderstanding {
        let boardIds = Set(compendium.board.slots)
        return DayCompassEngine.understand(
            state: dayCompass,
            personalization: state.settings.personalization,
            boardCardIds: boardIds
        )
    }

    func completeDayCompass(answers: [String: String]) {
        var current = state.settings.dayCompass ?? DayCompassState()
        current.answers = answers
        current.completedAt = Date().timeIntervalSince1970 * 1000
        current.lastTriedAt = current.completedAt
        current.completedDay = dayKey()
        state.settings.dayCompass = current
        save()
    }

    func decideDayCompassCard(_ cardId: String, status: String) {
        var current = state.settings.dayCompass ?? DayCompassState()
        if let idx = current.decisions.firstIndex(where: { $0.id == cardId }) {
            current.decisions[idx].status = status
            current.decisions[idx].decidedAt = Date().timeIntervalSince1970 * 1000
        } else {
            current.decisions.append(DayCompassDecision(id: cardId, status: status))
        }
        state.settings.dayCompass = current
        save()
    }

    func clearDayCompassDismissals() {
        guard var current = state.settings.dayCompass else { return }
        current.decisions.removeAll { $0.status == "dismissed" }
        state.settings.dayCompass = current
        save()
    }

    func resetDayCompassAnswers() {
        guard var current = state.settings.dayCompass else { return }
        current.answers = [:]
        current.completedAt = nil
        current.completedDay = nil
        current.decisions = []
        state.settings.dayCompass = current
        save()
    }
}
