import SwiftUI

struct WatchTodayView: View {
    @EnvironmentObject private var model: WatchModel

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                if let snapshot = model.snapshot {
                    ring(snapshot)
                    macroRow(snapshot)

                    if let lastAdded = model.lastAdded {
                        Text("Added \(lastAdded)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.green)
                            .lineLimit(1)
                    }

                    recents(snapshot)
                    footer(snapshot)
                } else {
                    placeholder
                }
            }
            .padding(.horizontal, 2)
            .padding(.bottom, 6)
        }
        .onAppear { model.start() }
    }

    // MARK: - Ring

    private func ring(_ snapshot: WatchSnapshot) -> some View {
        let goal = snapshot.goals.calories
        let consumed = snapshot.consumed.calories
        let progress = goal > 0 ? min(consumed / goal, 1) : 0
        let left = max(goal - consumed, 0)
        let over = goal > 0 && consumed > goal

        return ZStack {
            Circle()
                .stroke(Color.secondary.opacity(0.22), lineWidth: 8)

            Circle()
                .trim(from: 0, to: max(progress, 0.001))
                .stroke(
                    over ? Color.orange : Color.green,
                    style: StrokeStyle(lineWidth: 8, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))

            VStack(spacing: 0) {
                Text(goal > 0 ? "\(Int(left.rounded()))" : "—")
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                Text(over ? "over" : (goal > 0 ? "left" : "set goal"))
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 98, height: 98)
        .padding(.top, 6)
    }

    // MARK: - Macros

    private func macroRow(_ snapshot: WatchSnapshot) -> some View {
        HStack(spacing: 4) {
            macroCell("P", value: snapshot.consumed.protein, goal: snapshot.goals.protein)
            macroCell("F", value: snapshot.consumed.fat, goal: snapshot.goals.fat)
            macroCell("C", value: snapshot.consumed.carbs, goal: snapshot.goals.carbs)
        }
    }

    private func macroCell(_ label: String, value: Double, goal: Double) -> some View {
        VStack(spacing: 1) {
            Text("\(Int(value.rounded()))")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
            Text("\(label) / \(Int(goal.rounded()))")
                .font(.system(size: 8))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.secondary.opacity(0.14))
        )
    }

    // MARK: - Quick log

    @ViewBuilder
    private func recents(_ snapshot: WatchSnapshot) -> some View {
        if !snapshot.recents.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("LOG AGAIN")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)

                ForEach(snapshot.recents.prefix(5)) { food in
                    Button {
                        model.add(food)
                    } label: {
                        HStack(spacing: 6) {
                            VStack(alignment: .leading, spacing: 0) {
                                Text(food.name)
                                    .font(.system(size: 12, weight: .medium))
                                    .lineLimit(1)
                                if !food.serving.isEmpty {
                                    Text(food.serving)
                                        .font(.system(size: 9))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            Spacer(minLength: 2)
                            Text("\(Int(food.calories.rounded()))")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(.green)
                        }
                        .contentShape(Rectangle())
                        .padding(.vertical, 5)
                    }
                    .buttonStyle(.plain)

                    if food.id != snapshot.recents.prefix(5).last?.id {
                        Divider()
                    }
                }
            }
            .padding(.top, 4)
        }
    }

    private func footer(_ snapshot: WatchSnapshot) -> some View {
        HStack {
            if snapshot.streak > 0 {
                Label("\(snapshot.streak) day streak", systemImage: "flame")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(snapshot.updated, style: .time)
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
        }
        .padding(.top, 2)
    }

    // MARK: - Empty state

    private var placeholder: some View {
        VStack(spacing: 8) {
            Image(systemName: "iphone")
                .font(.system(size: 22))
                .foregroundStyle(.green)

            Text("Open Macro on your iPhone")
                .font(.system(size: 12, weight: .medium))
                .multilineTextAlignment(.center)

            Text("Your day syncs over from the phone.")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button("Try again") {
                model.refresh()
            }
            .font(.system(size: 11))
        }
        .padding(.top, 24)
    }
}
