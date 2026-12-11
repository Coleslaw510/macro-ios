import SwiftUI

struct AddFoodSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    let date: Date

    @State private var path: [Route] = []

    enum Route: Hashable {
        case manual
        case barcode
        case ai
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 12) {
                    methodButton(
                        title: "Scan a barcode",
                        subtitle: "Packaged food, looked up automatically",
                        symbol: "barcode.viewfinder",
                        tint: Palette.green
                    ) { path.append(.barcode) }

                    methodButton(
                        title: "Describe it with AI",
                        subtitle: "Type a meal or snap a photo",
                        symbol: "sparkles",
                        tint: Palette.orange
                    ) { path.append(.ai) }

                    methodButton(
                        title: "Enter it manually",
                        subtitle: "You know the numbers already",
                        symbol: "square.and.pencil",
                        tint: Palette.blue
                    ) { path.append(.manual) }

                    if !store.recentFoods(limit: 8).isEmpty {
                        recents
                    }
                }
                .padding(18)
            }
            .background(Palette.paper)
            .navigationTitle("Add food")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .manual:
                    ManualEntryView(date: date, entry: nil) { dismiss() }
                case .barcode:
                    BarcodeFlowView(date: date) { dismiss() }
                case .ai:
                    AIEntryView(date: date) { dismiss() }
                }
            }
        }
    }

    private var recents: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "Log again")
                .padding(.top, 10)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(store.recentFoods(limit: 8)) { food in
                        Button {
                            quickAdd(food)
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(food.name)
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(Palette.ink)
                                    .lineLimit(1)
                                Text("\(Int(food.totals.calories.rounded())) kcal")
                                    .font(.caption2)
                                    .foregroundStyle(Palette.inkSoft)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(Palette.card)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(Palette.hairline, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func methodButton(title: String,
                              subtitle: String,
                              symbol: String,
                              tint: Color,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(tint)
                    .frame(width: 46, height: 46)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(tint.opacity(0.12))
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.ink)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(Palette.inkSoft)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 6)

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.inkSoft.opacity(0.6))
            }
            .card(padding: 14)
        }
        .buttonStyle(.plain)
    }

    private func quickAdd(_ food: FoodEntry) {
        var copy = food
        copy.id = UUID()
        copy.date = date
        copy.createdAt = Date()
        copy.meal = MealType.current
        store.add(copy)
        dismiss()
    }
}
