import SwiftUI
import SwiftData
import WidgetKit

struct FocusTimerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    let habit: Habit
    let date: Date

    private var color: Color { Color(hex: habit.colorHex) }

    @State private var totalSeconds: TimeInterval
    @State private var remainingSeconds: TimeInterval
    @State private var isRunning = false
    @State private var targetEndDate: Date? = nil
    @State private var finished = false

    init(habit: Habit, date: Date = .now) {
        self.habit = habit
        self.date = date
        let targetMinutes: Double
        if habit.kind == .duration {
            let already = habit.value(on: date)
            let remaining = max(1, habit.effectiveTarget - already)
            targetMinutes = remaining
        } else {
            targetMinutes = 15
        }
        let secs = targetMinutes * 60
        _totalSeconds = State(initialValue: secs)
        _remainingSeconds = State(initialValue: secs)
    }

    private var progress: Double {
        guard totalSeconds > 0 else { return 0 }
        return min(1, max(0, 1 - (remainingSeconds / totalSeconds)))
    }

    private var formattedRemaining: String {
        let clamped = max(0, Int(remainingSeconds.rounded(.up)))
        let mins = clamped / 60
        let secs = clamped % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 28) {
                VStack(spacing: 8) {
                    SymbolSquare(symbol: habit.symbol, color: color, size: 54, filled: true)
                    Text(habit.name)
                        .font(.system(.title2, design: .rounded, weight: .bold))
                    if !habit.motivation.isEmpty {
                        Text(habit.motivation)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                }
                .padding(.top, 12)

                TimelineView(.periodic(from: .now, by: 0.25)) { timeline in
                    let displaySeconds: TimeInterval = {
                        if isRunning, let end = targetEndDate {
                            return max(0, end.timeIntervalSince(timeline.date))
                        }
                        return remainingSeconds
                    }()
                    let ringProgress = totalSeconds > 0 ? min(1, max(0, 1 - (displaySeconds / totalSeconds))) : 0

                    ZStack {
                        ProgressRing(progress: ringProgress, color: finished ? .green : color, lineWidth: 16)
                            .frame(width: 240, height: 240)
                        VStack(spacing: 6) {
                            Text(finished ? "Done!" : format(displaySeconds))
                                .font(.system(size: 52, weight: .bold, design: .rounded))
                                .monospacedDigit()
                            Text(isRunning ? "Stay focused" : (finished ? "Session logged" : "Ready when you are"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .onChange(of: displaySeconds <= 0.05 && isRunning) { _, reachedZero in
                        if reachedZero {
                            completeSession(elapsedSeconds: totalSeconds)
                        }
                    }
                }

                // Quick preset durations
                if !isRunning && !finished {
                    HStack(spacing: 10) {
                        ForEach([5, 10, 15, 25, 45], id: \.self) { mins in
                            let selected = Int((totalSeconds / 60).rounded()) == mins
                            Button("\(mins)m") {
                                totalSeconds = TimeInterval(mins * 60)
                                remainingSeconds = totalSeconds
                            }
                            .font(.system(.subheadline, design: .rounded, weight: .semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .foregroundStyle(selected ? .white : .primary)
                            .background(
                                Capsule()
                                    .fill(selected ? color : Color(.secondarySystemFill))
                            )
                            .buttonStyle(.plain)
                        }
                    }
                }

                Spacer()

                if finished {
                    Button {
                        dismiss()
                    } label: {
                        Text("Back to habit")
                            .font(.system(.headline, design: .rounded, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .padding(.horizontal)
                } else {
                    HStack(spacing: 14) {
                        Button {
                            resetTimer()
                        } label: {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.title3.weight(.semibold))
                                .frame(width: 56, height: 56)
                                .background(Color(.secondarySystemFill), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Reset timer")

                        Button {
                            toggleTimer()
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: isRunning ? "pause.fill" : "play.fill")
                                Text(isRunning ? "Pause" : "Start Focus")
                            }
                            .font(.system(.headline, design: .rounded, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(color.gradient, in: Capsule())
                        }
                        .buttonStyle(.plain)

                        Button {
                            addOneMinute()
                        } label: {
                            Text("+1m")
                                .font(.system(.subheadline, design: .rounded, weight: .bold))
                                .frame(width: 56, height: 56)
                                .background(Color(.secondarySystemFill), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Add one minute")
                    }
                    .padding(.horizontal)

                    Button {
                        let elapsed = max(60, totalSeconds - currentRemaining())
                        completeSession(elapsedSeconds: elapsed)
                    } label: {
                        Text("Log & Finish Early")
                            .font(.system(.subheadline, design: .rounded, weight: .semibold))
                            .foregroundStyle(color)
                    }
                    .padding(.bottom, 8)
                }
            }
            .padding(.bottom, 20)
            .navigationTitle("Focus Timer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .sensoryFeedback(.success, trigger: finished)
        }
    }

    private func format(_ seconds: TimeInterval) -> String {
        let clamped = max(0, Int(seconds.rounded(.up)))
        let mins = clamped / 60
        let secs = clamped % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    private func currentRemaining() -> TimeInterval {
        if isRunning, let end = targetEndDate {
            return max(0, end.timeIntervalSince(.now))
        }
        return remainingSeconds
    }

    private func toggleTimer() {
        if isRunning {
            remainingSeconds = currentRemaining()
            targetEndDate = nil
            isRunning = false
        } else {
            targetEndDate = Date.now.addingTimeInterval(remainingSeconds)
            isRunning = true
        }
    }

    private func resetTimer() {
        isRunning = false
        targetEndDate = nil
        remainingSeconds = totalSeconds
    }

    private func addOneMinute() {
        totalSeconds += 60
        remainingSeconds += 60
        if let end = targetEndDate {
            targetEndDate = end.addingTimeInterval(60)
        }
    }

    private func completeSession(elapsedSeconds: TimeInterval) {
        isRunning = false
        targetEndDate = nil
        remainingSeconds = 0
        finished = true

        let loggedMinutes = max(1, (elapsedSeconds / 60).rounded())
        if habit.kind == .duration {
            habit.increment(by: loggedMinutes, on: date)
        } else {
            habit.setCompleted(true, on: date)
        }
        try? context.save()
        HabitMirror.refreshFromStore(context)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
