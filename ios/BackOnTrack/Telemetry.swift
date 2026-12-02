import Foundation
import SwiftUI

/// Logs how many cards are used each day, so the user can see their rhythm
/// over time. Nothing is scored or streaked — just a quiet record.
final class TelemetryManager: ObservableObject {
    static let shared = TelemetryManager()

    private let defaults = UserDefaults.standard
    private let storeKey = "bot.telemetryCardCountsByDay"

    @Published var cardCountsByDay: [String: Int] = [:]

    private init() {
        if let data = defaults.data(forKey: storeKey),
           let dict = try? JSONDecoder().decode([String: Int].self, from: data) {
            cardCountsByDay = dict
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(cardCountsByDay) {
            defaults.set(data, forKey: storeKey)
        }
    }

    /// Call whenever a card is placed onto the day board.
    func noteCardPlaced(on date: String = todayKey()) {
        cardCountsByDay[date, default: 0] += 1
        persist()
    }

    /// The number of cards placed on a given day.
    func count(for date: String) -> Int {
        cardCountsByDay[date, default: 0]
    }

    /// The last `days` days with counts, newest first.
    func recent(days: Int = 14) -> [(date: String, count: Int)] {
        let calendar = Calendar.current
        return (0..<days).compactMap { offset -> (date: String, count: Int)? in
            guard let date = calendar.date(byAdding: .day, value: -offset, to: Date()) else { return nil }
            let key = todayKey(for: date)
            return (date: key, count: cardCountsByDay[key, default: 0])
        }
    }

    /// Total cards placed across all recorded days.
    var totalCardsPlaced: Int {
        cardCountsByDay.values.reduce(0, +)
    }

    /// The busiest day's count.
    var peakDayCount: Int {
        cardCountsByDay.values.max() ?? 0
    }
}

private func todayKey(for date: Date = Date()) -> String {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    return f.string(from: date)
}

struct TelemetryView: View {
    @EnvironmentObject var store: AppStore
    @StateObject private var telemetry = TelemetryManager.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Card use")
                    .font(.system(.largeTitle, design: .serif).weight(.bold))
                    .foregroundStyle(BotComic.ink)
                    .padding(.horizontal, 18)
                    .padding(.top, 8)

                VStack(alignment: .leading, spacing: 8) {
                    Text("\(telemetry.totalCardsPlaced) cards placed in total")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(BotComic.ink)
                    Text("A quiet record of how many cards you load onto the day. No scores, no streaks.")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(BotComic.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 18)

                let recent = telemetry.recent(days: 14)
                if recent.allSatisfy({ $0.count == 0 }) {
                    Text("No cards recorded yet. Pull a card from the deck onto the day to start.")
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(BotComic.inkSoft)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 18)
                        .padding(16)
                        .comicPanel(face: BotComic.paperHi, flat: true)
                } else {
                    ForEach(recent, id: \.date) { day in
                        dayRow(day)
                    }
                }

                Spacer(minLength: 20)
            }
        }
        .background(BotComic.paper.ignoresSafeArea())
        .navigationTitle("Card use")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func dayRow(_ day: (date: String, count: Int)) -> some View {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        let date = f.date(from: day.date) ?? Date()
        let df = DateFormatter()
        df.dateFormat = "EEE d MMM"
        let label = df.string(from: date)
        let isToday = day.date == todayKey()
        return HStack(spacing: 12) {
            Text(label)
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(BotComic.ink)
                .frame(width: 70, alignment: .leading)
            if day.count == 0 {
                Text("—")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(BotComic.inkFaint)
                    .frame(width: 24, alignment: .trailing)
            } else {
                Text("\(day.count)")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(BotComic.ink)
                    .frame(width: 24, alignment: .trailing)
            }
            GeometryReader { geo in
                let maxCount = max(telemetry.peakDayCount, 1)
                let width = geo.size.width * CGFloat(day.count) / CGFloat(maxCount)
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(BotComic.rule.opacity(0.5))
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(isToday ? BotComic.zone(.focus).face : BotComic.zone(.focus).soft)
                        .frame(width: width)
                }
                .frame(height: 10)
            }
            .frame(height: 10)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 6)
        .comicPanel(face: BotComic.paperHi, flat: true)
    }
}
