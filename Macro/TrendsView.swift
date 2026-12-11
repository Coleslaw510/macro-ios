import SwiftUI
import Charts

struct TrendsView: View {
    @EnvironmentObject private var store: AppStore

    @State private var range = 14
    @State private var metric: Metric = .calories
    @State private var showWeightSheet = false
    @State private var detailDay: DayBox?

    enum Metric: String, CaseIterable, Identifiable {
        case calories = "Calories"
        case protein = "Protein"
        var id: String { rawValue }
    }

    private var goals: Goals { store.data.goals }

    private var weightPoints: [WeightPoint] {
        store.sortedWeights.map { entry in
            WeightPoint(id: entry.id, date: entry.date, value: store.displayWeight(entry.weightKg))
        }
    }

    private var dayStats: [DayStat] {
        store.dayStats(last: range)
    }

    var body: some View {
        ZStack {
            Palette.paper.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 14) {
                    header
                    weightCard
                    intakeCard
                    statsCard
                    historyCard
                    Color.clear.frame(height: 30)
                }
                .padding(.horizontal, 18)
                .padding(.top, 6)
            }
        }
        .sheet(isPresented: $showWeightSheet) {
            WeightEntrySheet()
                .environmentObject(store)
        }
        .sheet(item: $detailDay) { day in
            DayDetailSheet(day: day.id)
                .environmentObject(store)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Progress")
                .font(.system(size: 34, weight: .semibold, design: .serif))
                .foregroundStyle(Palette.ink)
            Text("How the weeks are going")
                .font(.subheadline)
                .foregroundStyle(Palette.inkSoft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 4)
    }

    // MARK: - Weight

    private var weightCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                SectionLabel(text: "Weight")
                Spacer()
                Button {
                    showWeightSheet = true
                } label: {
                    Label("Log", systemImage: "plus")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Palette.green)
                }
            }

            if let latest = weightPoints.last {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(String(format: "%.1f", latest.value))
                        .font(.system(size: 30, weight: .semibold, design: .serif))
                        .foregroundStyle(Palette.ink)
                    Text(store.weightUnit)
                        .font(.subheadline)
                        .foregroundStyle(Palette.inkSoft)
                    Spacer()
                    if let delta = weightDelta {
                        Text(deltaText(delta))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(delta <= 0 ? Palette.green : Palette.orange)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Capsule().fill((delta <= 0 ? Palette.green : Palette.orange).opacity(0.12)))
                    }
                }

                if weightPoints.count > 1 {
                    Chart(weightPoints) { point in
                        AreaMark(
                            x: .value("Date", point.date),
                            yStart: .value("Low", weightDomain.lowerBound),
                            yEnd: .value("Weight", point.value)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Palette.green.opacity(0.22), Palette.green.opacity(0.02)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .interpolationMethod(.catmullRom)

                        LineMark(
                            x: .value("Date", point.date),
                            y: .value("Weight", point.value)
                        )
                        .foregroundStyle(Palette.green)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .interpolationMethod(.catmullRom)

                        PointMark(
                            x: .value("Date", point.date),
                            y: .value("Weight", point.value)
                        )
                        .foregroundStyle(Palette.green)
                        .symbolSize(26)
                    }
                    .chartYScale(domain: weightDomain)
                    .chartXAxis {
                        AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                            AxisGridLine().foregroundStyle(Palette.hairline)
                            AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                        }
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading) { _ in
                            AxisGridLine().foregroundStyle(Palette.hairline)
                            AxisValueLabel()
                        }
                    }
                    .frame(height: 150)
                } else {
                    Text("Log your weight a few more times to see the line.")
                        .font(.caption)
                        .foregroundStyle(Palette.inkSoft)
                        .padding(.vertical, 6)
                }
            } else {
                EmptyHint(
                    symbol: "scalemass",
                    title: "No weigh-ins yet",
                    message: "Add your weight now and then — the trend line does the rest."
                )
            }
        }
        .card()
    }

    private var weightDomain: ClosedRange<Double> {
        let values = weightPoints.map { $0.value }
        guard let low = values.min(), let high = values.max() else { return 0...1 }
        if low == high {
            return (low - 2)...(high + 2)
        }
        let padding = max((high - low) * 0.25, 1)
        return (low - padding)...(high + padding)
    }

    private var weightDelta: Double? {
        let cutoff = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date.distantPast
        let recent = weightPoints.filter { $0.date >= cutoff }
        guard recent.count > 1, let first = recent.first, let last = recent.last else { return nil }
        return last.value - first.value
    }

    private func deltaText(_ delta: Double) -> String {
        let arrow = delta < 0 ? "↓" : (delta > 0 ? "↑" : "→")
        return "\(arrow) \(String(format: "%.1f", abs(delta))) \(store.weightUnit)"
    }

    // MARK: - Intake

    private var intakeCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                SectionLabel(text: "Daily intake")
                Spacer()
                Picker("Range", selection: $range) {
                    Text("7d").tag(7)
                    Text("14d").tag(14)
                    Text("30d").tag(30)
                }
                .pickerStyle(.segmented)
                .frame(width: 150)
            }

            Picker("Metric", selection: $metric) {
                ForEach(Metric.allCases) { item in
                    Text(item.rawValue).tag(item)
                }
            }
            .pickerStyle(.segmented)

            Chart {
                ForEach(dayStats) { stat in
                    BarMark(
                        x: .value("Day", stat.day, unit: .day),
                        y: .value("Amount", metric == .calories ? stat.macros.calories : stat.macros.protein)
                    )
                    .foregroundStyle(barColor(for: stat))
                    .cornerRadius(4)
                }

                if metric == .calories && goals.calories > 0 {
                    RuleMark(y: .value("Goal", goals.calories))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .foregroundStyle(Palette.inkSoft.opacity(0.7))
                        .annotation(position: .top, alignment: .leading) {
                            Text("goal")
                                .font(.system(size: 9))
                                .foregroundStyle(Palette.inkSoft)
                        }
                }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: range > 14 ? 7 : 3)) { _ in
                    AxisGridLine().foregroundStyle(Palette.hairline)
                    AxisValueLabel(format: .dateTime.month(.defaultDigits).day())
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading) { _ in
                    AxisGridLine().foregroundStyle(Palette.hairline)
                    AxisValueLabel()
                }
            }
            .frame(height: 180)

            HStack(spacing: 16) {
                legendDot(color: Palette.green, label: "On target")
                legendDot(color: Palette.orange, label: "Over goal")
                legendDot(color: Palette.track, label: "Nothing logged")
            }
        }
        .card()
    }

    private func barColor(for stat: DayStat) -> Color {
        let value = metric == .calories ? stat.macros.calories : stat.macros.protein
        let goal = metric == .calories ? goals.calories : goals.protein
        if value <= 0 { return Palette.track }
        if goal > 0 && value > goal * 1.05 { return Palette.orange }
        return Palette.green
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(Palette.inkSoft)
        }
    }

    // MARK: - Stats

    private var statsCard: some View {
        HStack(spacing: 0) {
            statBlock(value: "\(store.streak)", label: "day streak")
            divider
            statBlock(value: "\(store.loggedDayCount(last: range))/\(range)", label: "days logged")
            divider
            statBlock(value: "\(averageCalories)", label: "avg kcal")
        }
        .card()
    }

    private var divider: some View {
        Rectangle()
            .fill(Palette.hairline)
            .frame(width: 1, height: 34)
    }

    private func statBlock(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 20, weight: .semibold, design: .serif))
                .foregroundStyle(Palette.ink)
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(Palette.inkSoft)
        }
        .frame(maxWidth: .infinity)
    }

    private var averageCalories: String {
        let logged = dayStats.filter { !$0.macros.isEmpty }
        guard !logged.isEmpty else { return "–" }
        let total = logged.reduce(0.0) { $0 + $1.macros.calories }
        return "\(Int((total / Double(logged.count)).rounded()))"
    }

    // MARK: - History

    private var historyCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel(text: "Recent days")
                .padding(.bottom, 4)

            ForEach(dayStats.suffix(10).reversed()) { stat in
                Button {
                    detailDay = DayBox(id: stat.day)
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(stat.day.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Palette.ink)
                            Text(stat.macros.isEmpty
                                 ? "Nothing logged"
                                 : "P\(Int(stat.macros.protein.rounded())) · F\(Int(stat.macros.fat.rounded())) · C\(Int(stat.macros.carbs.rounded()))")
                                .font(.caption)
                                .foregroundStyle(Palette.inkSoft)
                        }

                        Spacer()

                        Text(stat.macros.isEmpty ? "–" : "\(Int(stat.macros.calories.rounded()))")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(stat.macros.isEmpty ? Palette.inkSoft : Palette.ink)

                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Palette.inkSoft.opacity(0.5))
                    }
                    .padding(.vertical, 9)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if stat.id != dayStats.suffix(10).first?.id {
                    Divider().overlay(Palette.hairline)
                }
            }
        }
        .card()
    }
}

// MARK: - Weight sheet

struct WeightEntrySheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var date = Date()
    @State private var value = ""

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Weight today")
                        .font(.system(size: 24, weight: .semibold, design: .serif))
                        .foregroundStyle(Palette.ink)

                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        TextField("0.0", text: $value)
                            .keyboardType(.decimalPad)
                            .font(.system(size: 40, weight: .semibold, design: .serif))
                            .foregroundStyle(Palette.ink)
                            .textFieldStyle(.plain)
                        Text(store.weightUnit)
                            .font(.headline)
                            .foregroundStyle(Palette.inkSoft)
                    }
                }
                .card()

                DatePicker("Date", selection: $date, displayedComponents: .date)
                    .font(.subheadline)
                    .foregroundStyle(Palette.ink)
                    .padding(.horizontal, 4)

                Button {
                    save()
                } label: {
                    Text("Save weight")
                }
                .buttonStyle(PrimaryButtonStyle(enabled: parsedValue != nil))
                .disabled(parsedValue == nil)

                Spacer()
            }
            .padding(18)
            .background(Palette.paper)
            .navigationTitle("Log weight")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { hideKeyboard() }
                }
            }
            .onAppear {
                if let latest = store.sortedWeights.last {
                    value = String(format: "%.1f", store.displayWeight(latest.weightKg))
                }
            }
        }
    }

    private var parsedValue: Double? {
        let cleaned = value.replacingOccurrences(of: ",", with: ".")
        guard let number = Double(cleaned), number > 0 else { return nil }
        return number
    }

    private func save() {
        guard let parsedValue else { return }
        let kg = store.kilograms(fromDisplay: parsedValue)
        store.addWeight(WeightEntry(date: date, weightKg: kg))
        dismiss()
    }
}

// MARK: - Day detail

struct DayDetailSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    let day: Date

    private var entries: [FoodEntry] {
        store.entries(on: day)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    let totals = store.totals(on: day)

                    HStack(spacing: 0) {
                        miniStat("\(Int(totals.calories.rounded()))", "kcal")
                        miniDivider
                        miniStat("\(Int(totals.protein.rounded()))", "protein")
                        miniDivider
                        miniStat("\(Int(totals.fat.rounded()))", "fat")
                        miniDivider
                        miniStat("\(Int(totals.carbs.rounded()))", "carbs")
                    }
                    .card()

                    if entries.isEmpty {
                        EmptyHint(symbol: "leaf", title: "Nothing logged", message: "No food was recorded on this day.")
                            .card()
                    } else {
                        ForEach(MealType.allCases) { meal in
                            let items = entries.filter { $0.meal == meal }
                            if !items.isEmpty {
                                VStack(alignment: .leading, spacing: 10) {
                                    SectionLabel(text: meal.title)
                                    ForEach(items) { entry in
                                        HStack {
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(entry.name)
                                                    .font(.subheadline)
                                                    .foregroundStyle(Palette.ink)
                                                if !entry.subtitle.isEmpty {
                                                    Text(entry.subtitle)
                                                        .font(.caption2)
                                                        .foregroundStyle(Palette.inkSoft)
                                                }
                                            }
                                            Spacer()
                                            Text("\(Int(entry.totals.calories.rounded()))")
                                                .font(.subheadline.weight(.medium))
                                                .foregroundStyle(Palette.ink)
                                        }
                                    }
                                }
                                .card()
                            }
                        }
                    }
                }
                .padding(18)
            }
            .background(Palette.paper)
            .navigationTitle(day.formatted(.dateTime.month(.abbreviated).day()))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var miniDivider: some View {
        Rectangle().fill(Palette.hairline).frame(width: 1, height: 28)
    }

    private func miniStat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 17, weight: .semibold, design: .serif))
                .foregroundStyle(Palette.ink)
            Text(label)
                .font(.system(size: 9))
                .foregroundStyle(Palette.inkSoft)
        }
        .frame(maxWidth: .infinity)
    }
}
