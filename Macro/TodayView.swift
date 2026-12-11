import SwiftUI

struct TodayView: View {
    @EnvironmentObject private var store: AppStore

    @State private var selectedDate = Calendar.current.startOfDay(for: Date())
    @State private var showAdd = false
    @State private var editing: FoodEntry?

    private var isToday: Bool {
        Calendar.current.isDateInToday(selectedDate)
    }

    private var totals: Macros {
        store.totals(on: selectedDate)
    }

    private var goals: Goals {
        store.data.goals
    }

    private var dayEntries: [FoodEntry] {
        store.entries(on: selectedDate)
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Palette.paper.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 14) {
                    header
                    summaryCard
                    macrosCard
                    mealSection
                    Color.clear.frame(height: 84)
                }
                .padding(.horizontal, 18)
                .padding(.top, 6)
            }

            addButton
        }
        .sheet(isPresented: $showAdd) {
            AddFoodSheet(date: selectedDate)
                .environmentObject(store)
        }
        .sheet(item: $editing) { entry in
            NavigationStack {
                ManualEntryView(date: entry.date, entry: entry) { editing = nil }
                    .environmentObject(store)
                    .navigationTitle("Edit food")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { editing = nil }
                        }
                    }
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(isToday ? "Today" : selectedDate.formatted(.dateTime.weekday(.wide)))
                    .font(.system(size: 34, weight: .semibold, design: .serif))
                    .foregroundStyle(Palette.ink)
                Text(selectedDate.formatted(.dateTime.month(.wide).day().year()))
                    .font(.subheadline)
                    .foregroundStyle(Palette.inkSoft)
            }

            Spacer()

            HStack(spacing: 8) {
                navButton(symbol: "chevron.left") { shift(-1) }
                navButton(symbol: "chevron.right", disabled: isToday) { shift(1) }
            }
        }
        .padding(.top, 4)
    }

    private func navButton(symbol: String, disabled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(disabled ? Palette.inkSoft.opacity(0.35) : Palette.ink)
                .frame(width: 38, height: 38)
                .background(Circle().fill(Palette.card))
                .overlay(Circle().strokeBorder(Palette.hairline, lineWidth: 1))
        }
        .disabled(disabled)
    }

    private func shift(_ days: Int) {
        guard let next = Calendar.current.date(byAdding: .day, value: days, to: selectedDate) else { return }
        if next > Calendar.current.startOfDay(for: Date()) { return }
        selectedDate = next
    }

    // MARK: - Summary

    private var summaryCard: some View {
        HStack(spacing: 20) {
            CalorieRing(consumed: totals.calories, goal: goals.calories)

            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Eaten")
                        .font(.caption)
                        .foregroundStyle(Palette.inkSoft)
                    Text("\(Int(totals.calories.rounded())) kcal")
                        .font(.system(size: 19, weight: .semibold, design: .serif))
                        .foregroundStyle(Palette.ink)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("Goal")
                        .font(.caption)
                        .foregroundStyle(Palette.inkSoft)
                    Text(goals.calories > 0 ? "\(Int(goals.calories.rounded())) kcal" : "Not set")
                        .font(.system(size: 19, weight: .semibold, design: .serif))
                        .foregroundStyle(Palette.ink)
                }

                Text(remainingNote)
                    .font(.footnote)
                    .foregroundStyle(Palette.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .card()
    }

    private var remainingNote: String {
        guard goals.calories > 0 else { return "Set your goals in Settings." }
        let diff = goals.calories - totals.calories
        if diff >= 0 {
            return "\(Int(diff.rounded())) kcal left today"
        }
        return "\(Int(abs(diff).rounded())) kcal over goal"
    }

    private var macrosCard: some View {
        VStack(spacing: 15) {
            MacroRow(title: "Protein", value: totals.protein, goal: goals.protein, color: Palette.green)
            MacroRow(title: "Fat", value: totals.fat, goal: goals.fat, color: Palette.orange)
            MacroRow(title: "Carbs", value: totals.carbs, goal: goals.carbs, color: Palette.blue)
        }
        .card()
    }

    // MARK: - Meals

    private var mealSection: some View {
        VStack(spacing: 12) {
            if dayEntries.isEmpty {
                emptyState
            } else {
                ForEach(MealType.allCases) { meal in
                    let items = dayEntries.filter { $0.meal == meal }
                    if !items.isEmpty {
                        mealCard(meal: meal, items: items)
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            EmptyHint(
                symbol: "leaf",
                title: isToday ? "Nothing logged yet" : "No food on this day",
                message: "Scan a barcode, describe your meal, or type the numbers in yourself."
            )
            Button {
                showAdd = true
            } label: {
                Label("Add food", systemImage: "plus")
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .card()
    }

    private func mealCard(meal: MealType, items: [FoodEntry]) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: meal.symbol)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Palette.green)
                Text(meal.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                Spacer()
                Text("\(Int(items.reduce(0) { $0 + $1.totals.calories }.rounded())) kcal")
                    .font(.footnote)
                    .foregroundStyle(Palette.inkSoft)
            }
            .padding(.bottom, 10)

            ForEach(items) { entry in
                Button {
                    editing = entry
                } label: {
                    entryRow(entry)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button(role: .destructive) {
                        store.delete(entry)
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }

                if entry.id != items.last?.id {
                    Divider().overlay(Palette.hairline)
                }
            }
        }
        .card(padding: 16)
    }

    private func entryRow(_ entry: FoodEntry) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.name)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                if !entry.subtitle.isEmpty {
                    Text(entry.subtitle)
                        .font(.caption)
                        .foregroundStyle(Palette.inkSoft)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 3) {
                Text("\(Int(entry.totals.calories.rounded()))")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                Text("P\(Int(entry.totals.protein.rounded())) · F\(Int(entry.totals.fat.rounded())) · C\(Int(entry.totals.carbs.rounded()))")
                    .font(.system(size: 10))
                    .foregroundStyle(Palette.inkSoft)
            }
        }
        .padding(.vertical, 9)
        .contentShape(Rectangle())
    }

    // MARK: - Add button

    private var addButton: some View {
        Button {
            showAdd = true
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 23, weight: .semibold))
                .foregroundStyle(Palette.paper)
                .frame(width: 58, height: 58)
                .background(Circle().fill(Palette.green))
                .shadow(color: Color.black.opacity(0.18), radius: 12, x: 0, y: 6)
        }
        .padding(.trailing, 20)
        .padding(.bottom, 16)
        .accessibilityLabel("Add food")
    }
}
