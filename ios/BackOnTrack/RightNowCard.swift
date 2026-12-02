import SwiftUI

struct RightNowCard: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var whisper: WhisperManager
    var disabled: Bool = false
    var onIntention: () -> Void = {}
    var onAnchor: () -> Void = {}
    @State private var showingPause = false

    private struct Suggestion {
        let title: String
        let detail: String
        let icon: String
        let tint: Color
        let action: Action
        enum Action { case wake, bed, pause, intention, anchor }
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let suggestion = suggestion(at: context.date)
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    ComicKicker(text: "Right now", color: BotComic.ink.opacity(0.85))
                    Spacer()
                    Text(timeLabel(context.date))
                        .font(.system(.caption2, design: .rounded))
                        .foregroundStyle(BotComic.inkFaint)
                }
                HStack(spacing: 12) {
                    ZStack {
                        Image(systemName: suggestion.icon)
                            .font(.title2)
                            .foregroundStyle(suggestion.tint.opacity(0.9))
                            .frame(width: 40, height: 40)
                        Circle()
                            .stroke(suggestion.tint.opacity(0.35), lineWidth: 1.5)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(suggestion.title)
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .foregroundStyle(BotComic.ink)
                        Text(suggestion.detail)
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(BotComic.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.top, 2)

                Button(disabled ? "Done for today" : actionLabel(suggestion.action)) {
                    perform(suggestion.action)
                }
                .disabled(disabled)
                .font(.system(.footnote, design: .rounded).weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background {
                    let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
                    ZStack {
                        shape.fill(BotComic.ink).offset(x: 3, y: 3)
                        shape.fill(suggestion.tint)
                        shape.stroke(BotComic.ink, lineWidth: 2)
                    }
                }
                .padding(.trailing, 3)
                .padding(.bottom, 3)
                .comicSpacing(6)
                .buttonStyle(.plain)
                .disabled(disabled)
                .opacity(disabled ? 0.55 : 1)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .comicPanel(face: BotComic.paperHi, flat: true)
            .comicSpacing()
            .sheet(isPresented: $showingPause) {
                CodingPauseSheet().environmentObject(store)
            }
        }
    }

    private func suggestion(at date: Date) -> Suggestion {
        // A bed/wake time logged after midnight completes the previous night's
        // record, so check the sleep-aware day key rather than today's calendar day.
        let today = sleepDayKey(for: date)
        let record = store.state.days[today]
        let hour = Calendar.current.component(.hour, from: date)
        let mood = record?.mood
        let focus = store.state.settings.personalization?.focusLabel ?? "a gentle pause"
        let gap = Program.daysSince(store.state.settings.program30.lastDoneAt)

        if mood == "low" {
            return Suggestion(title: "Make it smaller", detail: "One breath, one look around — whatever is least.", icon: "minus.circle", tint: BotComic.zone(.housework).soft, action: .anchor)
        }
        if hour >= 5 && hour < 12 && record?.wakeTime == nil {
            return Suggestion(title: "Log your wake time", detail: "Even after a rough night, the real time is useful.", icon: "sunrise.fill", tint: BotComic.zone(.morning).soft, action: .wake)
        }
        if hour >= 20 && record?.bedTime == nil {
            return Suggestion(title: "Log bedtime", detail: "Whenever you get there is the right time.", icon: "bed.double.fill", tint: BotComic.zone(.anchors).deep, action: .bed)
        }
        if gap >= 3 && store.state.settings.program30.loaded {
            return Suggestion(title: "Your invitation is waiting", detail: "Nothing to catch up on. Come back gently.", icon: "sparkles", tint: BotComic.zone(.freeTime).soft, action: .anchor)
        }
        if focus != "a gentle pause" {
            return Suggestion(title: "A pause before \(focus.lowercased())", detail: "One minute to stop gently, if you want to.", icon: "pause.circle.fill", tint: BotComic.zone(.focus).soft, action: .pause)
        }
        if record?.intention.isEmpty ?? true {
            return Suggestion(title: "Choose one intention", detail: "A word, a feeling, a direction. Nothing more.", icon: "sparkles", tint: BotComic.zone(.freeTime).soft, action: .intention)
        }
        return Suggestion(title: "Pick one small anchor", detail: "One thing, given a minute or two.", icon: "leaf.fill", tint: BotComic.zone(.anchors).soft, action: .anchor)
    }

    private func actionLabel(_ action: Suggestion.Action) -> String {
        switch action {
        case .wake: return "Log now"
        case .bed: return "Log now"
        case .pause: return "Open pause"
        case .intention: return "Add intention"
        case .anchor: return "Show me"
        }
    }

    private func perform(_ action: Suggestion.Action) {
        if disabled { return }
        switch action {
        case .wake:
            store.logTime("wake")
            Haptics.gentle()
            whisper.show("noted.")
        case .bed:
            store.logTime("bed")
            Haptics.gentle()
            whisper.show("noted.")
        case .pause:
            Haptics.gentle()
            showingPause = true
        case .intention: onIntention()
        case .anchor: onAnchor()
        }
    }

    private func timeLabel(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "EEE, HH:mm"
        return f.string(from: date)
    }
}
