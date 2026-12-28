import SwiftUI

struct WidgetGuideView: View {
    private struct Step {
        let icon: String
        let title: String
        let detail: String
    }

    private let steps: [Step] = [
        Step(icon: "hand.tap.fill",
             title: "Enter edit mode",
             detail: "Long-press an empty spot on your Home Screen until the apps jiggle."),
        Step(icon: "plus.circle.fill",
             title: "Add a widget",
             detail: "Tap the + button in the top corner, then search for Habits."),
        Step(icon: "square.grid.2x2.fill",
             title: "Choose a widget style",
             detail: "Pick Habit Calendar for a single-habit month/year heatmap, or Today Overview to check off multiple habits interactively."),
        Step(icon: "slider.horizontal.3",
             title: "Configure Habit Calendar",
             detail: "Long-press the Habit Calendar widget, tap Edit Widget, and enter the exact habit name."),
        Step(icon: "checkmark.circle.fill",
             title: "Check off directly",
             detail: "Tap the checkbox or + button right inside your Home Screen widget — no need to open the app."),
    ]

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Interactive Widgets", systemImage: "calendar.badge.plus")
                        .font(.headline)
                        .foregroundStyle(.tint)
                    Text("Habits v2 ships with two Home Screen widgets: the single-habit Heatmap Calendar (Small, Medium, & Lock Screen) and the interactive Today Overview dashboard (Medium & Large).")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
            }

            Section {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .top, spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(.tint.opacity(0.15))
                                .frame(width: 34, height: 34)
                            Image(systemName: step.icon)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.tint)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(index + 1). \(step.title)")
                                .font(.subheadline.weight(.semibold))
                            Text(step.detail)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            Section {
                Label {
                    Text("Tip: For quantitative habits like water or reading, tapping the + button in a widget logs one step instantly.")
                } icon: {
                    Image(systemName: "lightbulb.fill")
                        .foregroundStyle(.yellow)
                }
                .font(.footnote)
            }
        }
        .navigationTitle("Widget Setup")
        .navigationBarTitleDisplayMode(.inline)
    }
}
