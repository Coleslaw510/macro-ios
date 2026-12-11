import SwiftUI
import PhotosUI

struct AIEntryView: View {
    @EnvironmentObject private var store: AppStore

    let date: Date
    let onDone: () -> Void

    @State private var text = ""
    @State private var image: UIImage?
    @State private var pickerItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var isLoading = false
    @State private var errorText: String?
    @State private var results: [AIFoodItem] = []
    @State private var selected: Set<UUID> = []
    @State private var meal = MealType.current
    @FocusState private var textFocused: Bool

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                describeCard

                if results.isEmpty {
                    analyzeButton
                } else {
                    resultsCard
                    addButton
                }

                Text("Estimates only. Tap any logged item afterwards to fix the numbers.")
                    .font(.caption2)
                    .foregroundStyle(Palette.inkSoft)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)

                Color.clear.frame(height: 30)
            }
            .padding(18)
        }
        .background(Palette.paper)
        .navigationTitle("AI food")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { hideKeyboard() }
            }
        }
        .sheet(isPresented: $showCamera) {
            CameraPicker { picked in
                image = picked
            }
            .ignoresSafeArea()
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let picked = UIImage(data: data) {
                    await MainActor.run { image = picked }
                }
            }
        }
        .alert("Couldn't analyze", isPresented: Binding(
            get: { errorText != nil },
            set: { if !$0 { errorText = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorText ?? "")
        }
    }

    // MARK: - Input

    private var describeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(text: "What did you eat?")

            ZStack(alignment: .topLeading) {
                if text.isEmpty {
                    Text("Two eggs on toast with butter and a coffee with milk…")
                        .font(.subheadline)
                        .foregroundStyle(Palette.inkSoft.opacity(0.7))
                        .padding(.top, 8)
                        .padding(.leading, 4)
                        .allowsHitTesting(false)
                }
                TextEditor(text: $text)
                    .focused($textFocused)
                    .font(.subheadline)
                    .foregroundStyle(Palette.ink)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 96)
            }

            Divider().overlay(Palette.hairline)

            if let image {
                HStack(spacing: 12) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 64, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    Text("Photo attached")
                        .font(.footnote)
                        .foregroundStyle(Palette.inkSoft)

                    Spacer()

                    Button {
                        self.image = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Palette.inkSoft)
                    }
                }
            }

            HStack(spacing: 10) {
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Label("Photo", systemImage: "photo")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Palette.green)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(Palette.greenSoft))
                }

                Button {
                    showCamera = true
                } label: {
                    Label("Camera", systemImage: "camera")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Palette.green)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(Palette.greenSoft))
                }

                Spacer()
            }
        }
        .card()
    }

    private var analyzeButton: some View {
        Button {
            analyze()
        } label: {
            HStack(spacing: 8) {
                if isLoading {
                    ProgressView().tint(Palette.paper)
                } else {
                    Image(systemName: "sparkles")
                }
                Text(isLoading ? "Estimating…" : "Estimate nutrition")
            }
        }
        .buttonStyle(PrimaryButtonStyle(enabled: canAnalyze && !isLoading))
        .disabled(!canAnalyze || isLoading)
    }

    private var canAnalyze: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || image != nil
    }

    // MARK: - Results

    private var resultsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                SectionLabel(text: "Found \(results.count) item\(results.count == 1 ? "" : "s")")
                Spacer()
                Button("Start over") {
                    results = []
                    selected = []
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(Palette.green)
            }

            ForEach(results) { item in
                Button {
                    toggle(item)
                } label: {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: selected.contains(item.id) ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 20))
                            .foregroundStyle(selected.contains(item.id) ? Palette.green : Palette.inkSoft.opacity(0.5))

                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.name)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Palette.ink)
                            if !item.serving.isEmpty {
                                Text(item.serving)
                                    .font(.caption)
                                    .foregroundStyle(Palette.inkSoft)
                            }
                            Text("P\(Int(item.protein.rounded())) · F\(Int(item.fat.rounded())) · C\(Int(item.carbs.rounded()))")
                                .font(.system(size: 10))
                                .foregroundStyle(Palette.inkSoft)
                        }

                        Spacer(minLength: 6)

                        Text("\(Int(item.calories.rounded())) kcal")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Palette.ink)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if item.id != results.last?.id {
                    Divider().overlay(Palette.hairline)
                }
            }

            Divider().overlay(Palette.hairline)

            Picker("Meal", selection: $meal) {
                ForEach(MealType.allCases) { type in
                    Text(type.title).tag(type)
                }
            }
            .pickerStyle(.segmented)
        }
        .card()
    }

    private var addButton: some View {
        Button {
            addSelected()
        } label: {
            Text("Add \(selected.count) item\(selected.count == 1 ? "" : "s") to \(meal.title.lowercased())")
        }
        .buttonStyle(PrimaryButtonStyle(enabled: !selected.isEmpty))
        .disabled(selected.isEmpty)
    }

    private func toggle(_ item: AIFoodItem) {
        if selected.contains(item.id) {
            selected.remove(item.id)
        } else {
            selected.insert(item.id)
        }
    }

    // MARK: - Actions

    private func analyze() {
        let key = Keychain.loadAPIKey()
        guard !key.isEmpty else {
            errorText = AIError.missingKey.errorDescription
            return
        }

        textFocused = false
        isLoading = true

        Task {
            do {
                let items = try await OpenAIService.analyze(
                    text: text,
                    image: image,
                    apiKey: key,
                    model: store.data.model,
                    baseURL: store.data.baseURL,
                    provider: store.data.provider
                )
                await MainActor.run {
                    results = items
                    selected = Set(items.map { $0.id })
                    isLoading = false
                }
            } catch {
                await MainActor.run {
                    errorText = error.localizedDescription
                    isLoading = false
                }
            }
        }
    }

    private func addSelected() {
        for item in results where selected.contains(item.id) {
            let entry = FoodEntry(
                name: item.name,
                serving: item.serving,
                quantity: 1,
                calories: item.calories,
                protein: item.protein,
                fat: item.fat,
                carbs: item.carbs,
                meal: meal,
                date: date,
                source: .ai
            )
            store.add(entry)
        }
        onDone()
    }
}
