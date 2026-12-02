import SwiftUI

private struct FocusSection: Identifiable {
    let id: String
    let title: String
    let icon: String
    let line: String
    let tasks: [ListItem]

    var isProgram: Bool { id == "program" }
}

struct FocusView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var whisper: WhisperManager
    @State private var index = 0
    @State private var finished = false

    private var isSunday: Bool {
        Calendar.current.component(.weekday, from: Date()) == 1
    }

    private var sections: [FocusSection] {
        var result: [FocusSection] = [
            FocusSection(id: "morning", title: "Morning", icon: "sun.max", line: "Begin gently. Nothing needs to be perfect.", tasks: store.state.settings.lists.morning),
            FocusSection(id: "anchors", title: "Daily anchors", icon: "leaf", line: "One thing that keeps the day steady.", tasks: store.state.settings.lists.anchors),
            FocusSection(id: "instead", title: "Instead of gaming", icon: "gamecontroller", line: "A softer way to land in the evening.", tasks: store.state.settings.lists.instead)
        ]
        let selfReg = store.state.settings.shelves.first(where: { $0.id == "sh_selfreg" })?.items ?? []
        if !selfReg.isEmpty {
            result.append(FocusSection(
                id: "selfreg",
                title: "Self-regulation",
                icon: "music.note",
                line: "Piano improvisation, a good shake, or one quiet note.",
                tasks: selfReg.map { ListItem(id: $0.id, text: $0.text, note: $0.note, small: $0.small, url: nil) }
            ))
        }
        if store.state.settings.program30.loaded {
            result.append(FocusSection(id: "program", title: "Quiet program", icon: "sparkles", line: "One invitation, at your pace.", tasks: []))
        }
        return result
    }

    var body: some View {
        NavigationStack {
            Group {
                if isSunday {
                    sundayView
                } else if sections.isEmpty {
                    emptyView
                } else {
                    focusView
                }
            }
            .background(BotComic.paper.ignoresSafeArea())
            .navigationBarHidden(true)
        }
    }

    private var sundayView: some View {
        VStack(spacing: 20) {
            Image(systemName: "moon.zzz")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(BotComic.ink)
                .frame(width: 100, height: 100)
                .background(BotComic.paperLo, in: Circle())
            Text("Rest is the practice.")
                .font(.system(.largeTitle, design: .serif).weight(.bold))
                .foregroundStyle(BotComic.ink)
                .multilineTextAlignment(.center)
            Text("No doing list today. Log sleep if you like, then let the day be quiet.")
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(BotComic.inkSoft)
                .multilineTextAlignment(.center)
            VStack(spacing: 10) {
                ComicButton("Log bedtime", systemImage: "bed.double.fill", face: BotComic.zone(.anchors).soft) {
                    store.logTime("bed")
                }
                ComicButton("Log wake time", systemImage: "sunrise.fill", face: BotComic.zone(.morning).soft) {
                    store.logTime("wake")
                }
            }
            .padding(.horizontal, 40)
            Spacer()
        }
        .padding(.top, 40)
    }

    private var emptyView: some View {
        VStack(spacing: 16) {
            Image(systemName: "sparkles")
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(BotComic.ink.opacity(0.5))
                .frame(width: 92, height: 92)
                .background(BotComic.paperLo, in: Circle())
            Text("Nothing to focus on yet.")
                .font(.system(.largeTitle, design: .serif).weight(.bold))
                .foregroundStyle(BotComic.ink)
                .multilineTextAlignment(.center)
            Text("Add a small card on Home, or borrow one from Shelves.")
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(BotComic.inkSoft)
                .multilineTextAlignment(.center)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var focusView: some View {
        let safeIndex = min(index, sections.count - 1)
        let section = sections[safeIndex]
        return VStack(spacing: 0) {
            Text("Focus")
                .font(.system(.largeTitle, design: .serif).weight(.bold))
                .foregroundStyle(BotComic.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 2)

            VStack(spacing: 14) {
                ZStack {
                    Image(systemName: section.icon)
                        .font(.system(size: 34, weight: .light))
                        .foregroundStyle(BotComic.ink.opacity(0.7))
                        .frame(width: 84, height: 84)
                    Circle()
                        .stroke(BotComic.ink.opacity(0.16), lineWidth: 1.5)
                }

                VStack(spacing: 6) {
                    Text(section.title)
                        .font(.system(.title2, design: .rounded).weight(.semibold))
                        .foregroundStyle(BotComic.ink)
                    Text(section.line)
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(BotComic.inkSoft)
                        .multilineTextAlignment(.center)
                }

                HStack(spacing: 6) {
                    ForEach(0..<sections.count, id: \.self) { i in
                        Capsule()
                            .fill(i == safeIndex ? BotComic.ink : BotComic.rule)
                            .frame(width: i == safeIndex ? 20 : 6, height: 6)
                    }
                }
                .padding(.top, 2)

                if section.isProgram {
                    ProgramCard()
                        .environmentObject(store)
                } else if section.tasks.isEmpty {
                    Text("Nothing here yet. One quiet thing is enough.")
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(BotComic.inkSoft)
                        .padding(16)
                        .frame(maxWidth: .infinity)
                        .comicPanel(face: BotComic.paperHi, flat: true)
                } else {
                    VStack(spacing: 0) {
                        ForEach(section.tasks) { task in
                            taskRow(task)
                            if task.id != section.tasks.last?.id {
                                Divider().overlay(BotComic.rule)
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .comicPanel(face: BotComic.paperHi, flat: true)
                }
            }
            .padding(.horizontal, 18)

            Spacer(minLength: 8)

            HStack(spacing: 12) {
                Button { if index > 0 { index -= 1 } } label: {
                    Image(systemName: "chevron.left")
                        .font(.title3)
                        .frame(width: 52, height: 52)
                        .background(BotComic.paperHi, in: Circle())
                        .foregroundStyle(BotComic.ink)
                }
                .buttonStyle(.plain)
                .disabled(index == 0)
                .opacity(index == 0 ? 0.45 : 1)
                .comicSpacing(4)

                Button {
                    if index < sections.count - 1 { index += 1 }
                    else { finished = true }
                } label: {
                    Text(safeIndex == sections.count - 1 ? "Done" : "Next")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background {
                            let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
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

                if safeIndex < sections.count - 1 {
                    Color.clear.frame(width: 52, height: 52)
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 24)
        }
    }

    private var finishedView: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 52, weight: .light))
                .foregroundStyle(BotComic.ink)
                .frame(width: 92, height: 92)
                .background(BotComic.paperLo, in: Circle())
            Text("That's enough.")
                .font(.system(.largeTitle, design: .serif).weight(.bold))
                .foregroundStyle(BotComic.ink)
            Text("You don't need to finish everything. Come back whenever you want.")
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(BotComic.inkSoft)
                .multilineTextAlignment(.center)
            ComicButton("Start again") {
                finished = false
                index = 0
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func taskRow(_ task: ListItem) -> some View {
        let checked = store.state.days[todayKey()]?.checks[task.id] ?? false
        return HStack(alignment: .center, spacing: 12) {
            Button { toggle(task.id) } label: {
                Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(checked ? BotComic.ink : BotComic.inkFaint)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.text)

            VStack(alignment: .leading, spacing: 2) {
                Text(task.text)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(BotComic.ink)
                    .strikethrough(checked, color: BotComic.inkFaint)
                if let small = task.small, !small.isEmpty {
                    Text(small)
                        .font(.system(.caption2, design: .rounded))
                        .foregroundStyle(BotComic.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Spacer()
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }

    private func toggle(_ id: String) {
        if store.state.settings.doneForToday == todayKey() { return }
        let today = todayKey()
        if store.state.days[today] == nil { store.state.days[today] = DayRecord.empty(today) }
        let current = store.state.days[today]?.checks[id] ?? false
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            store.state.days[today]?.checks[id] = !current
        }
        store.save()
        Haptics.tap()
        if !current { whisper.show() }
    }
}
