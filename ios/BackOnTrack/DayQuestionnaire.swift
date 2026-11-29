import SwiftUI

/// A short, gentle questionnaire that helps someone find which cards belong
/// on their day. No labels, no scores, no diagnosis — just preferences that
/// map to the existing card kinds. Re-openable from Settings at any time.
struct DayQuestionnaire: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss

    /// The questions are deliberately concrete: what the day actually asks of
    /// you, rather than how you identify.
    private struct Question: Identifiable {
        let id: String
        let title: String
        let note: String
        let options: [Option]

        struct Option: Identifiable {
            let id: String
            let label: String
            /// Card kinds this answer makes more useful.
            let cards: [CardKind]
        }
    }

    private let questions: [Question] = [
        Question(
            id: "morning",
            title: "How does the day usually begin?",
            note: "Pick the one that feels most familiar.",
            options: [
                .init(id: "slow", label: "Slowly, with a quiet moment", cards: [.morning, .anchors]),
                .init(id: "rush", label: "Straight into people and messages", cards: [.communications, .morning]),
                .init(id: "uneven", label: "It varies, and that's the hard part", cards: [.anchors, .freeTime])
            ]
        ),
        Question(
            id: "pull",
            title: "What tends to pull at you?",
            note: "The thing that keeps coming back.",
            options: [
                .init(id: "work", label: "A project or study", cards: [.focus, .study]),
                .init(id: "people", label: "Messages and replies", cards: [.communications]),
                .init(id: "body", label: "The house, or my own rest", cards: [.housework, .recreation])
            ]
        ),
        Question(
            id: "rest",
            title: "What helps you come back to yourself?",
            note: "Anything that has worked before counts.",
            options: [
                .init(id: "move", label: "A walk or a stretch", cards: [.recreation, .anchors]),
                .init(id: "make", label: "Making something small", cards: [.study, .recreation]),
                .init(id: "quiet", label: "Time with nothing in it", cards: [.freeTime, .anchors])
            ]
        ),
        Question(
            id: "evening",
            title: "What should the evening leave room for?",
            note: "One thing is enough.",
            options: [
                .init(id: "people", label: "Reaching out", cards: [.communications]),
                .init(id: "play", label: "Something just for fun", cards: [.recreation, .freeTime]),
                .init(id: "tidy", label: "A calm, settled space", cards: [.housework, .freeTime])
            ]
        )
    ]

    @State private var answers: [String: String] = [:]
    @State private var page = 0

    private var current: Question { questions[page] }
    private var selected: Question.Option? {
        guard let id = answers[current.id] else { return nil }
        return current.options.first { $0.id == id }
    }

    private var suggestedCards: [CardKind] {
        var counts: [CardKind: Int] = [:]
        for question in questions {
            guard let id = answers[question.id],
                  let option = question.options.first(where: { $0.id == id }) else { continue }
            for kind in option.cards { counts[kind, default: 0] += 1 }
        }
        return counts
            .sorted { $0.value > $1.value || ($0.value == $1.value && $0.key.rawValue < $1.key.rawValue) }
            .prefix(3)
            .map(\.key)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ProgressView(value: Double(page + 1), total: Double(questions.count))
                    .tint(BotComic.ink)
                    .padding(.horizontal, 18)
                    .padding(.top, 8)

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        ComicKicker(text: "A few questions", color: BotComic.inkSoft)
                        Text(current.title)
                            .font(.system(.title2, design: .serif))
                            .foregroundStyle(BotComic.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(current.note)
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(BotComic.inkSoft)

                        VStack(spacing: 12) {
                            ForEach(current.options) { option in
                                ComicButton(
                                    option.label,
                                    systemImage: answers[current.id] == option.id ? "checkmark.circle.fill" : "circle"
                                ) {
                                    answers[current.id] = option.id
                                }
                            }
                        }
                    }
                    .padding(18)
                }

                ComicButton(page == questions.count - 1 ? "See my day" : "Next", systemImage: "arrow.right") {
                    if page == questions.count - 1 {
                        store.applyQuestionnaire(suggestedCards)
                        dismiss()
                    } else {
                        withAnimation(.easeOut(duration: 0.2)) { page += 1 }
                    }
                }
                .disabled(selected == nil)
                .padding(.horizontal, 18)
                .padding(.bottom, 18)
            }
            .background(BotComic.paper.ignoresSafeArea())
            .navigationTitle("Make it yours")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Not now") { dismiss() }
                        .font(.system(.subheadline, design: .rounded))
                }
            }
        }
    }
}
