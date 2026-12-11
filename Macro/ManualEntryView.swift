import SwiftUI

struct ManualEntryView: View {
    @EnvironmentObject private var store: AppStore

    let date: Date
    let existing: FoodEntry?
    let onDone: () -> Void

    @State private var name: String
    @State private var brand: String
    @State private var serving: String
    @State private var quantity: String
    @State private var calories: String
    @State private var protein: String
    @State private var fat: String
    @State private var carbs: String
    @State private var meal: MealType
    @State private var day: Date
    @State private var source: EntrySource

    @State private var showDeleteConfirm = false

    init(date: Date, entry: FoodEntry?, draft: FoodEntry? = nil, onDone: @escaping () -> Void) {
        let base = entry ?? draft
        self.date = date
        self.existing = entry
        self.onDone = onDone

        _name = State(initialValue: base?.name ?? "")
        _brand = State(initialValue: base?.brand ?? "")
        _serving = State(initialValue: base?.serving ?? "1 serving")
        _quantity = State(initialValue: Self.text(for: base?.quantity ?? 1))
        _calories = State(initialValue: Self.text(for: base?.calories ?? 0))
        _protein = State(initialValue: Self.text(for: base?.protein ?? 0))
        _fat = State(initialValue: Self.text(for: base?.fat ?? 0))
        _carbs = State(initialValue: Self.text(for: base?.carbs ?? 0))
        _meal = State(initialValue: base?.meal ?? MealType.current)
        _day = State(initialValue: base?.date ?? date)
        _source = State(initialValue: base?.source ?? .manual)
    }

    private static func text(for value: Double) -> String {
        if value == 0 { return "" }
        if value == value.rounded() { return String(Int(value)) }
        return String(format: "%.1f", value)
    }

    private static func number(_ text: String) -> Double {
        let cleaned = text.replacingOccurrences(of: ",", with: ".")
            .trimmingCharacters(in: .whitespaces)
        return Double(cleaned) ?? 0
    }

    private var quantityValue: Double {
        max(Self.number(quantity), 0.5)
    }

    private var totalCalories: Double {
        Self.number(calories) * quantityValue
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                foodCard
                servingCard
                nutritionCard
                whenCard

                Button(action: save) {
                    Text(existing == nil ? "Add to log" : "Save changes")
                }
                .buttonStyle(PrimaryButtonStyle(enabled: canSave))
                .disabled(!canSave)

                if existing != nil {
                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Text("Delete entry")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Palette.orange)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                }

                Color.clear.frame(height: 30)
            }
            .padding(18)
        }
        .background(Palette.paper)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { hideKeyboard() }
            }
        }
        .confirmationDialog("Delete this entry?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let existing { store.delete(existing) }
                onDone()
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    // MARK: - Cards

    private var foodCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "Food")
            TextField("What did you eat?", text: $name)
                .font(.system(size: 20, weight: .semibold, design: .serif))
                .foregroundStyle(Palette.ink)
                .textFieldStyle(.plain)
            Divider().overlay(Palette.hairline)
            TextField("Brand (optional)", text: $brand)
                .font(.subheadline)
                .foregroundStyle(Palette.ink)
                .textFieldStyle(.plain)
        }
        .card()
    }

    private var servingCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(text: "Serving")
            TextField("e.g. 1 cup, 150 g, 1 slice", text: $serving)
                .font(.subheadline)
                .foregroundStyle(Palette.ink)
                .textFieldStyle(.plain)

            HStack(spacing: 12) {
                Text("Servings")
                    .font(.subheadline)
                    .foregroundStyle(Palette.inkSoft)

                Spacer()

                HStack(spacing: 0) {
                    stepButton("minus") { adjustQuantity(-0.5) }
                    TextField("1", text: $quantity)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.center)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.ink)
                        .frame(width: 54)
                    stepButton("plus") { adjustQuantity(0.5) }
                }
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Palette.paper)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Palette.hairline, lineWidth: 1)
                )
            }

            Text("\(Int(totalCalories.rounded())) kcal total")
                .font(.caption)
                .foregroundStyle(Palette.inkSoft)
        }
        .card()
    }

    private func stepButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Palette.green)
                .frame(width: 38, height: 38)
        }
    }

    private func adjustQuantity(_ delta: Double) {
        let next = max(quantityValue + delta, 0.5)
        quantity = Self.text(for: next)
    }

    private var nutritionCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionLabel(text: "Nutrition per serving")

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                numericField("Calories", unit: "kcal", text: $calories)
                numericField("Protein", unit: "g", text: $protein)
                numericField("Fat", unit: "g", text: $fat)
                numericField("Carbs", unit: "g", text: $carbs)
            }
        }
        .card()
    }

    private func numericField(_ label: String, unit: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(Palette.inkSoft)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                TextField("0", text: text)
                    .keyboardType(.decimalPad)
                    .font(.system(size: 22, weight: .semibold, design: .serif))
                    .foregroundStyle(Palette.ink)
                    .textFieldStyle(.plain)
                Text(unit)
                    .font(.caption)
                    .foregroundStyle(Palette.inkSoft)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Palette.paper)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Palette.hairline, lineWidth: 1)
            )
        }
    }

    private var whenCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(text: "Meal & day")

            Picker("Meal", selection: $meal) {
                ForEach(MealType.allCases) { type in
                    Text(type.title).tag(type)
                }
            }
            .pickerStyle(.segmented)

            DatePicker("Day", selection: $day, displayedComponents: .date)
                .font(.subheadline)
                .foregroundStyle(Palette.ink)
        }
        .card()
    }

    // MARK: - Save

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        guard !trimmedName.isEmpty else { return }

        var entry = existing ?? FoodEntry(name: trimmedName)
        entry.name = trimmedName
        entry.brand = brand.trimmingCharacters(in: .whitespaces).isEmpty ? nil : brand.trimmingCharacters(in: .whitespaces)
        entry.serving = serving.trimmingCharacters(in: .whitespaces)
        entry.quantity = quantityValue
        entry.calories = Self.number(calories)
        entry.protein = Self.number(protein)
        entry.fat = Self.number(fat)
        entry.carbs = Self.number(carbs)
        entry.meal = meal
        entry.date = day
        entry.source = source

        if existing != nil {
            store.update(entry)
        } else {
            store.add(entry)
        }
        onDone()
    }
}
