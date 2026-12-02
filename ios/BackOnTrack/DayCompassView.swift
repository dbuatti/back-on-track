import SwiftUI

struct DayCompassView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var step = 0
    @State private var answers: [String: String] = [:]
    @State private var localStatus: [String: String] = [:]
    @State private var wakeDate = Date()

    private enum QuestionKind {
        case choice([(String, String)])
        case slider(title: String, low: String, high: String, range: ClosedRange<Int>)
        case wakeTime
    }

    private struct Question {
        let id: String
        let title: String
        let emoji: String
        let hint: String
        let kind: QuestionKind
    }

    private let questions: [Question] = [
        Question(
            id: "wake", title: "When did you wake up?", emoji: "🌅",
            hint: "Set the time — it logs to your sleep record, same as Wind down.",
            kind: .wakeTime
        ),
        Question(
            id: "energy", title: "How's your energy right now?", emoji: "⚡",
            hint: "Drag to where you are. This shapes how much lands on your day.",
            kind: .slider(title: "Energy", low: "Running on empty", high: "Ready to go", range: 1...5)
        ),
        Question(
            id: "room", title: "What do you want more room for today?", emoji: "🎈",
            hint: "Pick one. You can change it any time.",
            kind: .choice([
                ("learn", "Learning something new"),
                ("make", "Making or building"),
                ("people", "People and messages"),
                ("rest", "Rest or unstructured time"),
                ("move", "Moving my body"),
                ("home", "My home feeling okay"),
                ("fun", "Fun and play"),
                ("unsure", "Not sure")
            ])
        ),
        Question(
            id: "steady", title: "What steadies a day for you?", emoji: "🧭",
            hint: "Pick one.",
            kind: .choice([
                ("morning", "A calm morning routine"),
                ("walk", "A walk or movement"),
                ("read", "Reading or journaling"),
                ("sleep", "Sleep and rest"),
                ("quiet", "Quiet time alone"),
                ("people", "Being with people"),
                ("unsure", "Not sure")
            ])
        ),
        Question(
            id: "messages", title: "Messages and people during the day?", emoji: "💬",
            hint: "Pick one.",
            kind: .choice([
                ("set_time", "I like a set time for them"),
                ("forget", "I often forget to reply"),
                ("keep_out", "I'd rather keep them out of this"),
                ("unsure", "Not sure")
            ])
        ),
        Question(
            id: "pull", title: "Something you lose track of time with?", emoji: "⏳",
            hint: "Pick one.",
            kind: .choice([
                ("yes_track", "Yes — a gentle allowance would help"),
                ("yes_no_track", "Yes — but I'd rather not measure it"),
                ("no", "No, nothing like that"),
                ("unsure", "Not sure")
            ])
        ),
        Question(
            id: "table", title: "How much feels right on your table today?", emoji: "🃏",
            hint: "Pick one.",
            kind: .choice([
                ("few", "Just a couple of cards"),
                ("some", "Three or four"),
                ("full", "Up to five"),
                ("unsure", "I don't know yet")
            ])
        )
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                BotComic.paper.ignoresSafeArea()
                VStack(spacing: 0) {
                    progress
                    ScrollView {
                        VStack(spacing: 22) {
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
                    .foregroundStyle(BotComic.inkSoft)
                }
                if store.dayCompassCompletedToday {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Start fresh") {
                            store.resetDayCompassAnswers()
                            answers = [:]
                            localStatus = [:]
                            step = 0
                            wakeDate = Date()
                        }
                        .font(.system(.caption, design: .rounded).weight(.semibold))
                        .foregroundStyle(BotComic.inkSoft)
                    }
                }
            }
        }
        .onAppear {
            if !store.dayCompassCompletedToday {
                answers = [:]
                localStatus = [:]
                step = 0
                wakeDate = Date()
            } else {
                answers = store.dayCompass.answers
                for d in store.dayCompass.decisions {
                    localStatus[d.id] = d.status == "accepted" ? "added" : "skipped"
                }
                if let logged = answers["wake"],
                   let date = dateFromTimeString(logged) {
                    wakeDate = date
                }
            }
        }
    }

    private var progress: some View {
        HStack(spacing: 6) {
            ForEach(0..<(questions.count + 1), id: \.self) { i in
                Capsule()
                    .fill(i <= step ? BotComic.ink : BotComic.rule)
                    .frame(height: 5)
                    .frame(maxWidth: i <= step ? .infinity : 28)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
    }

    // MARK: Question

    private func questionView(_ q: Question) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Text(q.emoji)
                    .font(.system(size: 34))
                Text(q.title)
                    .font(.system(.largeTitle, design: .serif).weight(.bold))
                    .foregroundStyle(BotComic.ink)
            }
            Text(q.hint)
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(BotComic.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            switch q.kind {
            case .choice(let options):
                choiceView(q, options: options)
            case .slider(let title, let low, let high, let range):
                sliderView(q, title: title, low: low, high: high, range: range)
            case .wakeTime:
                wakeTimeView(q)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
    }

    private func choiceView(_ q: Question, options: [(String, String)]) -> some View {
        VStack(spacing: 10) {
            ForEach(options, id: \.0) { option in
                Button {
                    answers[q.id] = option.0
                } label: {
                    HStack(spacing: 10) {
                        Text(option.1).font(.system(.subheadline, design: .rounded)).foregroundStyle(BotComic.ink)
                        Spacer()
                        if answers[q.id] == option.0 {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(BotComic.ink)
                        } else {
                            Image(systemName: "circle").foregroundStyle(BotComic.inkFaint)
                        }
                    }
                    .padding(14)
                    .background(answers[q.id] == option.0 ? BotComic.zone(.focus).soft.opacity(0.5) : BotComic.paperHi, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(answers[q.id] == option.0 ? BotComic.zone(.focus).soft : BotComic.rule, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func sliderView(_ q: Question, title: String, low: String, high: String, range: ClosedRange<Int>) -> some View {
        let current = Int(answers[q.id] ?? "\(range.lowerBound)") ?? range.lowerBound
        return VStack(spacing: 14) {
            HStack {
                Text(title).font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(BotComic.ink)
                Spacer()
                Text("\(current)").font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(BotComic.ink)
            }
            Slider(value: Binding(
                get: { Double(current) },
                set: { answers[q.id] = String(Int($0.rounded())) }
            ), in: Double(range.lowerBound)...Double(range.upperBound), step: 1)
            .tint(BotComic.ink)
            HStack(spacing: 0) {
                Text(low).font(.system(.caption2, design: .rounded)).foregroundStyle(BotComic.inkSoft).frame(maxWidth: .infinity)
                Text(high).font(.system(.caption2, design: .rounded)).foregroundStyle(BotComic.inkSoft).frame(maxWidth: .infinity)
            }
        }
    }

    // Wake time — logs to the sleep record the same way Wind down does.
    private func wakeTimeView(_ q: Question) -> some View {
        let alreadyLogged = answers["wake"] != nil
        return VStack(spacing: 14) {
            DatePicker("", selection: $wakeDate, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .frame(maxHeight: 160)
                .disabled(alreadyLogged)

            Button(alreadyLogged ? "Logged \(timeString(wakeDate))" : "Log wake time") {
                let f = DateFormatter()
                f.dateFormat = "HH:mm"
                answers[q.id] = f.string(from: wakeDate)
                store.logTime("wake")
                Haptics.gentle()
            }
            .font(.system(.subheadline, design: .rounded).weight(.semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background {
                let shape = Capsule()
                ZStack {
                    shape.fill(BotComic.ink).offset(x: 3, y: 3)
                    shape.fill(BotComic.ink)
                    shape.stroke(BotComic.ink, lineWidth: 2)
                }
            }
            .padding(.trailing, 3)
            .padding(.bottom, 3)
            .buttonStyle(.plain)
            .disabled(alreadyLogged)
            .opacity(alreadyLogged ? 0.5 : 1)
        }
    }

    // MARK: Result

    private var resultView: some View {
        let understanding = store.dayCompassUnderstanding()
        return VStack(alignment: .leading, spacing: 14) {
            Text("Cards that might fit today")
                .font(.system(.largeTitle, design: .serif).weight(.bold)).foregroundStyle(BotComic.ink)
            Text("Suggestions, not a plan. Add one, some, or none.")
                .font(.system(.subheadline, design: .rounded)).foregroundStyle(BotComic.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            if understanding.suggestedCardIds.isEmpty {
                Text("Nothing to add right now. Your day is already shaped the way you chose.")
                    .font(.system(.subheadline, design: .rounded)).foregroundStyle(BotComic.inkSoft)
                    .padding(14).frame(maxWidth: .infinity)
                    .comicPanel(face: BotComic.paperHi, flat: true)
            } else {
                ForEach(understanding.suggestedCardIds, id: \.self) { id in
                    suggestionRow(id)
                }
            }
        }
        .padding(.bottom, 8)
    }

    private func suggestionRow(_ id: String) -> some View {
        let kind = CardKind(rawValue: id) ?? .freeTime
        let status = localStatus[id]
        return HStack(spacing: 12) {
            Text(kind.emoji).font(.system(size: 20))
            VStack(alignment: .leading, spacing: 2) {
                Text(kind.defaultTitle).font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(BotComic.ink)
                Text(reason(for: id)).font(.system(.caption2, design: .rounded)).foregroundStyle(BotComic.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if status == "added" {
                VStack(spacing: 2) {
                    Text("Added").font(.system(.caption2, design: .rounded).weight(.semibold)).foregroundStyle(BotComic.zone(kind).deep)
                    Button("Undo") { undo(id) }.font(.system(.caption2, design: .rounded)).foregroundStyle(BotComic.inkSoft)
                        .buttonStyle(.plain)
                }
            } else if status == "skipped" {
                VStack(spacing: 2) {
                    Text("Skipped").font(.system(.caption2, design: .rounded).weight(.semibold)).foregroundStyle(BotComic.inkSoft)
                    Button("Undo") { undo(id) }.font(.system(.caption2, design: .rounded)).foregroundStyle(BotComic.inkSoft)
                        .buttonStyle(.plain)
                }
            } else {
                HStack(spacing: 6) {
                    Button("Add") { accept(id) }
                        .font(.system(.caption2, design: .rounded).weight(.semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 10).padding(.vertical, 7)
                        .background {
                            let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
                            ZStack {
                                shape.fill(BotComic.ink).offset(x: 2, y: 2)
                                shape.fill(BotComic.zone(kind).face)
                                shape.stroke(BotComic.ink, lineWidth: 1.5)
                            }
                        }
                        .buttonStyle(.plain)
                    Button("Not now") { skip(id) }
                        .font(.system(.caption2, design: .rounded)).foregroundStyle(BotComic.inkSoft)
                        .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .comicPanel(face: BotComic.paperHi, flat: true)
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
            if !store.compendium.board.deck.contains(id) {
                store.moveCardToDeck(id)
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
        if var current = store.state.settings.dayCompass,
           let idx = current.decisions.firstIndex(where: { $0.id == id }) {
            current.decisions.remove(at: idx)
            store.state.settings.dayCompass = current
            store.save()
        }
    }

    // MARK: Bottom bar

    private var bottomBar: some View {
        HStack(spacing: 12) {
            if step > 0 && step < questions.count {
                Button { step -= 1 } label: {
                    Image(systemName: "chevron.left").frame(width: 52, height: 50)
                        .background(BotComic.paperHi, in: Capsule()).foregroundStyle(BotComic.ink)
                }.buttonStyle(.plain)
                .comicSpacing(4)
            }
            let q = questions[step]
            let answered = answers[q.id] != nil
            Button(action: advance) {
                HStack {
                    Text(step == questions.count ? "Done" : (answered ? "Continue" : "Skip question"))
                    Image(systemName: "arrow.right")
                }
                .font(.headline).frame(maxWidth: .infinity).frame(height: 50)
                .background {
                    let shape = Capsule()
                    ZStack {
                        shape.fill(BotComic.ink).offset(x: 3, y: 3)
                        shape.fill(BotComic.ink)
                        shape.stroke(BotComic.ink, lineWidth: 2)
                    }
                }
                .foregroundStyle(.white)
                .padding(.trailing, 3)
                .padding(.bottom, 3)
            }
            .buttonStyle(.plain)
            .disabled(!answered && step != questions.count)
            .opacity(!answered && step != questions.count ? 0.5 : 1)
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

// MARK: Helpers

private func timeString(_ date: Date) -> String {
    let f = DateFormatter()
    f.dateFormat = "HH:mm"
    return f.string(from: date)
}

private func dateFromTimeString(_ s: String) -> Date? {
    let f = DateFormatter()
    f.dateFormat = "HH:mm"
    return f.date(from: s)
}
