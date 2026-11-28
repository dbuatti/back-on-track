import SwiftUI

/// The evening side of the app. It replaces the whole day compendium rather
/// than sitting beside it: no doing-cards, no deck, nothing to keep up with.
struct WindDownModeView: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        WindDownView()
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 10) {
                    Text("The doing part is finished for today.")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(BotTheme.soft)
                    Spacer(minLength: 8)
                    Button("Back to the day") {
                        store.setModeOverride(.day)
                        Haptics.gentle()
                    }
                    .font(.system(.caption, design: .rounded).weight(.semibold))
                    .foregroundStyle(BotTheme.evening)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(BotTheme.eveningSoft, in: Capsule())
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .background(.bar)
            }
    }
}
