import SwiftUI

/// One zone, filling the whole screen with its own colour. A darker version of
/// that colour rises from the bottom as the zone is completed — one calm rise
/// per check, never a loop.
struct ZoneView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var whisper: WhisperManager
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let cardID: String

    @State private var adding = false
    @State private var newTask = ""
    @State private var newSmall = ""

    private var card: DayCard { store.compendium.card(cardID) ?? DayCard(kind: .freeTime) }
    private var palette: ZonePalette { BotComic.zone(card.kind) }
    private var progress: CardProgress { store.progress(for: card) }
    private var tasks: [ListItem] { store.zoneTasks(for: card) }
    private var doneForToday: Bool { store.state.settings.doneForToday == todayKey() }

    var body: some View {
        ZStack(alignment: .top) {
            palette.face.ignoresSafeArea()
            waterLayer

            VStack(spacing: 0) {
                header
                ScrollView {                    VStack(alignment: .leading, spacing: 16) {
                        if card.kind == .morning {
                            wakeCard
                        }
                        if card.kind == .addiction {
                            TimeBankPanel(card: card, palette: palette)
                        } else if card.progressMode == .timer {
                            ZoneTimerPanel(card: card, palette: palette)
                        }
                        if card.progressMode != .timer || !tasks.isEmpty {
                            taskPanel
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 24)
                }
                footer
            }
        }
        .gesture(
            DragGesture(minimumDistance: 80)
                .onEnded { value in
                    let horizontal = value.translation.width
                    let vertical = value.translation.height
                    if horizontal < -110 && abs(horizontal) > abs(vertical) * 1.6 {
                        dismiss()
                    }
                },
            including: .gesture
        )
        .alert("Add a task", isPresented: $adding) {
            TextField("Task", text: $newTask)
            Button("Add") {
                store.addZoneTask(newTask, small: "", to: card)
                newTask = ""
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    // MARK: Water

    private var waterLayer: some View {
        GeometryReader { geo in
            let level = progress.waterLevel
            ZStack(alignment: .bottom) {
                if reduceMotion {
                    Rectangle()
                        .fill(palette.deep.opacity(0.9))
                        .frame(height: geo.size.height * level)
                } else {
                    WaveShape(level: level)
                        .fill(
                            LinearGradient(
                                colors: [palette.deep.opacity(0.86), palette.deep],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .animation(.easeInOut(duration: 0.9), value: level)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { dismiss() } label: {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12, weight: .bold))
                    Text("Back to the day")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                }
                .foregroundStyle(BotComic.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background {
                    let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
                    ZStack {
                        shape.fill(BotComic.ink).offset(x: 2, y: 2)
                        shape.fill(BotComic.paperHi)
                        shape.stroke(BotComic.ink, lineWidth: 1.8)
                    }
                }
                .padding(.trailing, 2)
                .padding(.bottom, 2)
            }
            .buttonStyle(ComicPressStyle())
            .accessibilityIdentifier("zone-back")

            Text(store.displayTitle(for: card))
                .font(.system(.largeTitle, design: .serif))
                .foregroundStyle(BotComic.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, 14)
    }

    // MARK: Wake card

    /// The sleep-aware day: a wake time logged before 04:00 belongs to the
    /// previous night's record.
    private var sleepDay: String { sleepDayKey() }
    private var bedTime: String? { store.state.days[sleepDay]?.bedTime }
    private var wakeTime: String? { store.state.days[sleepDay]?.wakeTime }

    private var wakeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: "moon.stars.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(BotComic.ink.opacity(0.8))
                    .frame(width: 36, height: 36)
                    .background(BotComic.zone(.anchors).soft, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    ComicKicker(text: "Last night's sleep", color: BotComic.ink)
                    if let bed = bedTime, let wake = wakeTime {
                        Text("\(bed)  →  \(wake)")
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(BotComic.inkSoft)
                    } else if let logged = bedTime ?? wakeTime {
                        Text("Logged \(logged)")
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(BotComic.inkSoft)
                    } else {
                        Text("Not logged yet.")
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(BotComic.inkSoft)
                    }
                }
                Spacer(minLength: 6)
                VStack(spacing: 6) {
                    Button {
                        store.logTime("bed")
                        Haptics.gentle()
                        whisper.show("bedtime noted.")
                    } label: {
                        Text(bedTime == nil ? "Log bedtime" : "Update bedtime")
                            .font(.system(.caption, design: .rounded).weight(.bold))
                            .foregroundStyle(BotComic.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity)
                            .background {
                                let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
                                ZStack {
                                    shape.fill(BotComic.ink).offset(x: 2, y: 2)
                                    shape.fill(BotComic.zone(.anchors).deep)
                                    shape.stroke(BotComic.ink, lineWidth: 1.5)
                                }
                            }
                    }
                    .buttonStyle(ComicPressStyle())

                    Button {
                        store.logTime("wake")
                        Haptics.gentle()
                        whisper.show("wake time noted.")
                    } label: {
                        Text(wakeTime == nil ? "Log wake time" : "Update wake time")
                            .font(.system(.caption, design: .rounded).weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity)
                            .background {
                                let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
                                ZStack {
                                    shape.fill(BotComic.ink).offset(x: 2, y: 2)
                                    shape.fill(BotComic.zone(.morning).soft)
                                    shape.stroke(BotComic.ink, lineWidth: 1.5)
                                }
                            }
                    }
                    .buttonStyle(ComicPressStyle())
                }
            }
        }
        .padding(14)
        .comicPanel(face: BotComic.paperHi, flat: true)
        .comicSpacing()
    }

    // MARK: Tasks

    private var taskPanel: some View {
        VStack(spacing: 0) {
            if tasks.isEmpty {
                Text("Nothing here yet. Add one small thing if you want.")
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(BotComic.inkSoft)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
            } else {
                ForEach(tasks) { item in
                    taskRow(item)
                    if item.id != tasks.last?.id {
                        Divider().overlay(BotComic.rule)
                    }
                }
            }

            if !doneForToday {
                Divider().overlay(BotComic.rule)
                Button {
                    newTask = ""
                    newSmall = ""
                    adding = true
                } label: {
                    Label("Add a small thing", systemImage: "plus")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(BotComic.inkSoft)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 16)
            }
        }
        .padding(.vertical, 4)
        .comicPanel(face: BotComic.paperHi, flat: true)
        .comicSpacing()
    }

    private func taskRow(_ item: ListItem) -> some View {
        let checked = store.state.days[todayKey()]?.checks[item.id] ?? false
        return HStack(alignment: .center, spacing: 12) {
            Button { toggle(item.id) } label: {
                Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(checked ? BotComic.ink : BotComic.inkFaint)
            }
            .buttonStyle(.plain)
            .disabled(doneForToday)
            .opacity(doneForToday ? 0.55 : 1)
            .accessibilityLabel(item.text)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.text)
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(BotComic.ink)
                    .strikethrough(checked, color: BotComic.inkFaint)
                if let note = item.note, !note.isEmpty {
                    Text(note)
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(BotComic.inkSoft)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let urlString = item.url, let url = URL(string: urlString) {
                Link(destination: url) {
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(BotComic.ink)
                        .padding(8)
                        .background(BotComic.paperLo, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
    }


    // MARK: Footer

    private var footer: some View {
        VStack(spacing: 10) {
            DrainBar(remaining: progress.remaining, complete: progress.isComplete, height: 12)
            HStack(spacing: 10) {
                if card.progressMode == .manual {
                    ComicButton(progress.isComplete ? "Reopen" : "That's enough") {
                        if progress.isComplete { store.resetTimer(card) } else { store.finishTimer(card) }
                        Haptics.gentle()
                        whisper.show(progress.isComplete ? "back." : "enough.")
                    }
                }
                ComicButton("Back to the day", systemImage: "chevron.left") {
                    dismiss()
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 6)
        .background(palette.face)
    }

    // MARK: Actions

    private func toggle(_ id: String) {
        let today = todayKey()
        let wasChecked = store.state.days[today]?.checks[id] ?? false
        withAnimation(.easeInOut(duration: 0.45)) {
            store.toggleZoneTask(id)
        }
        Haptics.tap()
        if !wasChecked { whisper.show() }
    }
}

// MARK: - Water shape

struct WaveShape: Shape {
    /// How much of the height is filled, 0...1, measured from the bottom.
    var level: Double
    var amplitude: CGFloat = 8
    var wavelength: CGFloat = 150

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let clamped = min(1, max(0, level))
        guard clamped > 0.001 else { return path }
        let baseY = rect.height * (1 - clamped)
        path.move(to: CGPoint(x: 0, y: baseY))
        var x: CGFloat = 0
        while x <= rect.width {
            let y = baseY + amplitude * sin((x / wavelength) * 2 * .pi)
            path.addLine(to: CGPoint(x: x, y: y))
            x += 4
        }
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.closeSubpath()
        return path
    }
}

// MARK: - Time bank panel

/// The gentle daily allowance that rolls over. This is the Time page moved
/// onto the Home card: 30 minutes to begin with, unused minutes carried over.
struct TimeBankPanel: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var whisper: WhisperManager
    let card: DayCard
    let palette: ZonePalette

    @State private var askingUrge = false
    @State private var alternative: String?

    private var ct: CozyTimerState { store.state.settings.cozyTimer ?? CozyTimerState() }

    private var urgeEnabled: Bool {
        store.state.settings.compendium?.mode.askUrgeFirst ?? true
    }

    private func begin() {
        if urgeEnabled && !ct.active {
            alternative = store.state.settings.lists.instead.randomElement()?.text
            askingUrge = true
        } else {
            store.startCozy()
        }
        Haptics.gentle()
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let remaining = store.cozyRemaining(now: context.date)
            let running = ct.active
            VStack(spacing: 14) {
                Text(clock(remaining))
                    .font(.system(size: 46, weight: .light, design: .serif))
                    .monospacedDigit()
                    .foregroundStyle(BotComic.ink)
                    .accessibilityLabel("\(Int(remaining)) minutes left")

                ComicKicker(
                    text: running ? "being used" : "available",
                    color: BotComic.inkSoft
                )

                Text("\(Int(ct.bankedMinutes)) minutes in your allowance. Unused minutes roll over — no cap, no score.")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(BotComic.inkSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                ComicButton(
                    running ? "Pause" : "Begin",
                    systemImage: running ? "pause.fill" : "play.fill",
                    face: palette.soft
                ) {
                    if running {
                        store.stopCozy(finished: false)
                        Haptics.gentle()
                    } else {
                        begin()
                    }
                }

                if ct.bankedMinutes > 0 && !running {
                    Button("Use it all") {
                        store.stopCozy(finished: true)
                        Haptics.gentle()
                    }
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .foregroundStyle(BotComic.inkSoft)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(18)
            .comicPanel(face: BotComic.paperHi, flat: true)
            .comicSpacing()
            .onAppear { store.creditCozy() }
            .alert("Is this the urge, or the choice?", isPresented: $askingUrge) {
                Button("Start anyway") {
                    store.startCozy()
                    Haptics.gentle()
                }
                Button("Not right now") {
                    if let alternative {
                        whisper.show(alternative)
                    }
                    Haptics.gentle()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                if let alternative {
                    Text("Something else you could do: \(alternative)")
                } else {
                    Text("Nothing has to be spent right now.")
                }
            }
        }
    }

    private func clock(_ minutes: Double) -> String {
        let total = Int(max(0, minutes) * 60)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

// MARK: - Timer panel

struct ZoneTimerPanel: View {
    @EnvironmentObject var store: AppStore
    let card: DayCard
    let palette: ZonePalette

    private var timer: ZoneTimer? { store.timer(for: card.id) }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let current = timer
            let running = current?.startedAt != nil
            let remaining = CompendiumEngine.remainingSeconds(current, now: context.date)
            let finished = (current?.done ?? false) || remaining <= 0.0001

            VStack(spacing: 14) {
                Text(clock(finished ? 0 : remaining))
                    .font(.system(size: 46, weight: .light, design: .serif))
                    .monospacedDigit()
                    .foregroundStyle(BotComic.ink)
                    .accessibilityLabel("\(Int(ceil((finished ? 0 : remaining) / 60))) minutes left")

                ComicKicker(text: finished ? "that's enough" : (running ? "in progress" : "ready when you are"))

                HStack(spacing: 8) {
                    ForEach([15, 25, 45, 90], id: \.self) { minutes in
                        lengthButton(minutes, selected: Int((current?.plannedSeconds ?? card.plannedMinutes * 60) / 60) == minutes)
                    }
                }

                ComicButton(
                    running ? "Pause" : (finished ? "Again" : "Begin"),
                    systemImage: running ? "pause.fill" : "play.fill",
                    face: palette.soft
                ) {
                    if running {
                        store.pauseTimer(card)
                    } else {
                        if finished { store.resetTimer(card) }
                        store.startTimer(card)
                    }
                    Haptics.gentle()
                }

                if !finished {
                    Button("That's enough for now") {
                        store.finishTimer(card)
                        Haptics.gentle()
                    }
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .foregroundStyle(BotComic.inkSoft)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(18)
            .comicPanel(face: BotComic.paperHi, flat: true)
            .comicSpacing()
        }
    }

    private func lengthButton(_ minutes: Int, selected: Bool) -> some View {
        Button {
            store.setTimerLength(card, minutes: Double(minutes))
            Haptics.gentle()
        } label: {
            Text("\(minutes)")
                .font(.system(.caption, design: .rounded).weight(.bold))
                .foregroundStyle(selected ? BotComic.paperHi : BotComic.inkSoft)
                .frame(maxWidth: .infinity)
                .frame(height: 34)
                .background {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(selected ? BotComic.ink : BotComic.paperLo)
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .stroke(BotComic.ink, lineWidth: 1.5)
                )
        }
        .buttonStyle(ComicPressStyle())
        .accessibilityLabel("\(minutes) minutes")
    }

    private func clock(_ seconds: Double) -> String {
        let total = Int(ceil(max(0, seconds)))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
