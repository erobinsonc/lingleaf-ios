import SwiftUI
import LingleafCore

/// Today's reading against the daily goal, and the streak: a ring beside the text, or at the largest text sizes the
/// text across the card with a bar below it, so no word breaks and the stories stay near.
struct DailyGoalCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The ring grows with Dynamic Type so the minutes inside it keep fitting.
    @ScaledMetric(relativeTo: .title2) private var ringSize: CGFloat = 64

    var body: some View {
        let goal = model.state.settings.dailyGoalMinutes
        let seconds = model.state.readingLog.isEmpty ? 0 : model.library.secondsToday()
        let fraction = min(1, Double(seconds) / Double(max(goal, 1) * 60))
        let isLarge = typeSize.isAccessibilitySize
        // One layout that changes, not two cards: the texts stay the same views and grow in place when the size changes.
        let layout = isLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 16))
        layout {
            if !isLarge { ring(fraction: fraction, minutes: seconds / 60) }
            VStack(alignment: .leading, spacing: isLarge ? 8 : 4) {
                texts(goal: goal, minutes: seconds / 60, done: fraction >= 1)
            }
            if isLarge {
                ProgressView(value: fraction)
                    .tint(Brand.ink)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func texts(goal: Int, minutes: Int, done: Bool) -> some View {
        let streak = model.state.readingLog.isEmpty ? 0 : model.library.streak()
        Text(done ? "Today's goal done!" : "Read \(goal) minutes a day").font(.headline)
        Text("\(minutes) of \(goal) min today").foregroundStyle(Brand.secondaryText)
        if streak > 0 {
            Label("\(streak) days in a row", systemImage: "flame.fill")
                .font(.subheadline)
                .foregroundStyle(Brand.streak)
        }
    }

    private func ring(fraction: Double, minutes: Int) -> some View {
        ZStack {
            Circle().stroke(Color.secondary.opacity(0.2), lineWidth: 8)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(Brand.ink, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))
            // Hidden from VoiceOver: the headline and "N of M min today" already say it.
            if fraction >= 1 {
                Image(systemName: "checkmark").font(.title2.bold()).foregroundStyle(Brand.ink)
                    .accessibilityHidden(true)
            } else {
                // Identified for the UI tests: it gives way to the bar at the largest sizes, so its growth is measured apart.
                Text("\(minutes)").font(.title2.bold().monospacedDigit())
                    .accessibilityHidden(true).accessibilityIdentifier("daily-goal-minutes")
            }
        }
        .frame(width: ringSize, height: ringSize)
    }
}
