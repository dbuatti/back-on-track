import SwiftUI

struct DayCompassView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var step = 0
    @State private var answers: [String: String] = [:]
    @State private var localStatus: [String: String] = [:]

    private struct Question {
        let id: String
        let title: String
        let options: [(String, String)]
    }

    private let questions: [Question] = [
        Question(id: "wake", title: "When did you wake up today?",
                options: [("early","Before 7"),("mid","7 to 9"),("late","After 9"),("unsure","Not sure yet")]),
        Question(id: "room", title: "What do you wish you had a little more room for?",
                options: [("learn","Learning something new"),("make","Making or building"),("people","People and messages"),("rest","Rest or unstructured time"),("move","Moving my body"),("home","My home feeling okay"),("fun","Fun and play"),("unsure","Not sure")]),
        Question(id: "steady", title: "What helps a day feel steady?",
                options: [("morning","A calm morning routine"),("walk","A walk or movement"),("read","Reading or journaling"),("sleep","Sleep and rest"),("quiet","Quiet time alone"),("people","Being with people"),("unsure","Not sure")]),
        Question(id: "messages", title: "How do you feel about messages and people during the day?",
                options: [("set_time","I like a set time for them"),("forget","I often forget to reply"),("keep_out","I'd rather keep them out of this"),("unsure","Not sure")]),
        Question(id: "pull", title: "Is there something you enjoy that you sometimes lose track of time with?",
                options: [("yes_track","Yes — and seeing a gentle allowance would help"),("yes_no_track","Yes — but I'd rather not measure it"),("no","No, nothing like that"),("unsure","Not sure")]),
        Question(id: "table", title: "How much on your day table feels right?",
                options: [("few","Just a couple of cards"),("some","Three or four"),("full","Up to five"),("unsure","I don't know yet")])
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                BotTheme.backgroundGradient.ignoresSafeArea()
                VStack(spacing: 0) {
                    progress
                    ScrollView {
                        VStack(spacing: 20) {
                            if step < questions.count {
                                questionView(questions[step])
                            } else {
                                resultView
                            }
                        }
                        .padding(20)
                        .frame(maxWidth: .infinity)
                    }
                    bottomBar
                }
            }
            .navigationTitle("Day compass")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        if !store.dayCompassCompletedToday {
                            UserDefaults.standard.set(true, forKey: "bot.skipQuestionnaire")
                        }
                        dismiss()
                    }
                }
                if store.dayCompassCompletedToday {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Start fresh") {
                            store.resetDayCompassAnswers()
                            answers = [:]
                            step = 0
                        }
                        .font(.caption)
                    }
                }
            }
        }
        .onAppear {
            if !store.dayCompassCompletedToday {
                answers = [:]
                localStatus = [:]
                step = 0
            } else {
                answers = store.dayCompass.answers
                for d in store.dayCompass.decisions {
                    localStatus[d.id] = d.status == "accepted" ? "added" : "skipped"
                }
            }
        }
    }

    private var progress: some View {
        HStack(spacing: 8) {
            ForEach(0..<(questions.count + 1), id: \.self) { i in
                Capsule()
                    .fill(i <= step ? BotTheme.accent : BotTheme.line)
                    .frame(height: 5)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
    }

    private func questionView(_ q: Question) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(q.title)
                .font(BotTheme.titleFont)
                .foregroundStyle(BotTheme.ink)
            Text("Pick one. You can change it any time.")
                .font(.subheadline).foregroundStyle(BotTheme.soft)
            VStack(spacing: 10) {
                ForEach(q.options, id: \.0) { option in
                    Button {
                        answers[q.id] = option.0
                    } label: {
                        HStack {
                            Text(option.1).font(.subheadline).foregroundStyle(BotTheme.ink)
                            Spacer()
                            if answers[q.id] == option.0 {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(BotTheme.accent)
                            } else {
                                Image(systemName: "circle").foregroundStyle(BotTheme.soft)
                            }
                        }
                        .padding(14)
                        .background(answers[q.id] == option.0 ? BotTheme.accentSoft.opacity(0.4) : BotTheme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(answers[q.id] == option.0 ? BotTheme.accent.opacity(0.3) : BotTheme.line.opacity(0.3), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var resultView: some View {
        let understanding = store.dayCompassUnderstanding()
        return VStack(alignment: .leading, spacing: 14) {
            Text("Cards that might fit")
                .font(BotTheme.titleFont).foregroundStyle(BotTheme.ink)
            Text("Suggestions, not a plan. Add one, some, or none.")
                .font(.subheadline).foregroundStyle(BotTheme.soft)
            if understanding.suggestedCardIds.isEmpty {
                Text("Nothing to add right now. Your day is already shaped the way you chose.")
                    .font(.subheadline).foregroundStyle(BotTheme.soft)
                    .padding(14).background(BotTheme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else {
                ForEach(understanding.suggestedCardIds, id: \.self) { id in
                    suggestionRow(id)
                }
            }
        }
    }

    private func suggestionRow(_ id: String) -> some View {
        let kind = CardKind(rawValue: id) ?? .freeTime
        let status = localStatus[id]
        return HStack(spacing: 12) {
            Image(systemName: kind.systemImage)
                .foregroundStyle(BotTheme.accent).frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(kind.defaultTitle).font(.subheadline.weight(.semibold)).foregroundStyle(BotTheme.ink)
                Text(reason(for: id)).font(.caption).foregroundStyle(BotTheme.soft)
            }
            Spacer()
            if status == "added" {
                VStack(spacing: 2) {
                    Text("Added").font(.caption.weight(.semibold)).foregroundStyle(BotTheme.sage)
                    Button("Undo") { undo(id) }.font(.caption2).foregroundStyle(BotTheme.soft)
                }
            } else if status == "skipped" {
                VStack(spacing: 2) {
                    Text("Skipped").font(.caption.weight(.semibold)).foregroundStyle(BotTheme.soft)
                    Button("Undo") { undo(id) }.font(.caption2).foregroundStyle(BotTheme.soft)
                }
            } else {
                HStack(spacing: 6) {
                    Button("Add") { accept(id) }
                        .font(.caption.weight(.semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(BotTheme.accentGradient, in: Capsule())
                        .buttonStyle(.plain)
                    Button("Not now") { skip(id) }
                        .font(.caption).foregroundStyle(BotTheme.soft)
                        .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .background(BotTheme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func reason(for id: String) -> String {
        switch id {
        case "morning": return "A calm start might fit."
        case "anchors": return "Steady routines might fit."
        case "focus": return "A stretch of focus might fit."
        case "communications": return "A set place for messages."
        case "addiction": return "A gentle allowance for the thing that takes over."
        case "study": return "A little learning, if there's room."
        case "recreation": return "Something for the fun of it."
        case "housework": return "A corner of the place."
        case "freeTime": return "Room for nothing in particular."
        default: return "Might fit your day."
        }
    }

    private func accept(_ id: String) {
        store.decideDayCompassCard(id, status: "accepted")
        if store.canAddCard {
            store.placeCard(id, at: store.compendium.board.slots.count)
        } else {
            // board full: ensure card exists in deck
            if !store.compendium.board.deck.contains(id) {
                store.moveCardToDeck(id)
                // moveCardToDeck disables; re-enable
            }
        }
        localStatus[id] = "added"
        Haptics.gentle()
    }

    private func skip(_ id: String) {
        store.decideDayCompassCard(id, status: "dismissed")
        localStatus[id] = "skipped"
    }

    private func undo(_ id: String) {
        localStatus.removeValue(forKey: id)
        // revert decision? Keep simple: remove decision
        if var current = store.state.settings.dayCompass,
           let idx = current.decisions.firstIndex(where: { $0.id == id }) {
            current.decisions.remove(at: idx)
            store.state.settings.dayCompass = current
            store.save()
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            if step > 0 && step < questions.count {
                Button { step -= 1 } label: {
                    Image(systemName: "chevron.left").frame(width: 52, height: 50)
                        .background(BotTheme.card, in: Capsule()).foregroundStyle(BotTheme.ink)
                }.buttonStyle(.plain)
            }
            Button(action: advance) {
                HStack {
                    Text(step == questions.count ? "Done" : (answers[questions[step].id] == nil ? "Skip question" : "Continue"))
                    Image(systemName: "arrow.right")
                }
                .font(.headline).frame(maxWidth: .infinity).frame(height: 50)
                .background(BotTheme.accentGradient, in: Capsule()).foregroundStyle(.white)
            }
            .buttonStyle(.plain)
        }
        .padding(20)
    }

    private func advance() {
        if step < questions.count - 1 {
            step += 1
        } else if step == questions.count - 1 {
            store.completeDayCompass(answers: answers)
            step = questions.count
        } else {
            dismiss()
        }
    }
}
