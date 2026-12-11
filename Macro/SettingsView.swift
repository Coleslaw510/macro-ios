import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore

    @State private var apiKey = ""
    @State private var keyStatus: String?
    @State private var isTesting = false
    @State private var showImport = false
    @State private var showReset = false
    @State private var showShare = false
    @State private var shareItems: [Any] = []
    @State private var message: String?

    private var goals: Binding<Goals> {
        Binding(
            get: { store.data.goals },
            set: { store.data.goals = $0 }
        )
    }

    private var provider: AIProvider {
        store.data.provider
    }

    private var providerBinding: Binding<AIProvider> {
        Binding(
            get: { store.data.provider },
            set: { newValue in
                store.data.provider = newValue
                store.data.baseURL = newValue.defaultBaseURL
                store.data.model = newValue.defaultModel
            }
        )
    }

    var body: some View {
        ZStack {
            Palette.paper.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 14) {
                    header
                    goalsCard
                    unitsCard
                    aiCard
                    dataCard
                    aboutCard
                    Color.clear.frame(height: 30)
                }
                .padding(.horizontal, 18)
                .padding(.top, 6)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { hideKeyboard() }
            }
        }
        .onAppear {
            apiKey = Keychain.loadAPIKey()
        }
        .fileImporter(isPresented: $showImport, allowedContentTypes: [.json]) { result in
            importBackup(result)
        }
        .sheet(isPresented: $showShare) {
            ActivityView(items: shareItems)
        }
        .alert("Macro", isPresented: Binding(
            get: { message != nil },
            set: { if !$0 { message = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message ?? "")
        }
        .confirmationDialog("Erase all food and weight data?", isPresented: $showReset, titleVisibility: .visible) {
            Button("Erase everything", role: .destructive) {
                store.replaceAll(with: AppData(goals: store.data.goals))
                message = "Your log has been cleared."
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes every logged meal and weigh-in on this iPhone. It can't be undone.")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Settings")
                .font(.system(size: 34, weight: .semibold, design: .serif))
                .foregroundStyle(Palette.ink)
            Text("Goals, key and backup")
                .font(.subheadline)
                .foregroundStyle(Palette.inkSoft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 4)
    }

    // MARK: - Goals

    private var goalsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionLabel(text: "Daily goals")

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
                NumberField(label: "Calories", unit: "kcal", value: goals.calories)
                NumberField(label: "Protein", unit: "g", value: goals.protein)
                NumberField(label: "Fat", unit: "g", value: goals.fat)
                NumberField(label: "Carbs", unit: "g", value: goals.carbs)
            }

            Text("Changing these updates today's ring right away.")
                .font(.caption2)
                .foregroundStyle(Palette.inkSoft)
        }
        .card()
    }

    private var unitsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(text: "Body weight unit")

            Picker("Unit", selection: Binding(
                get: { store.data.usesPounds },
                set: { store.data.usesPounds = $0 }
            )) {
                Text("Pounds").tag(true)
                Text("Kilograms").tag(false)
            }
            .pickerStyle(.segmented)
        }
        .card()
    }

    // MARK: - AI

    private var aiCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(text: "AI food estimation")

            Picker("Provider", selection: providerBinding) {
                ForEach(AIProvider.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            .pickerStyle(.segmented)

            Text("Paste a key from \(provider.title). It is stored in this iPhone's keychain and only sent to the endpoint below.")
                .font(.caption)
                .foregroundStyle(Palette.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            SecureField(provider.keyHint, text: $apiKey)
                .font(.system(size: 15, design: .monospaced))
                .foregroundStyle(Palette.ink)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Palette.paper))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Palette.hairline, lineWidth: 1))
                .onChange(of: apiKey) { _, newValue in
                    // Pasting an OpenRouter key should switch the provider for you.
                    if newValue.hasPrefix("sk-or-") && store.data.provider != .openrouter {
                        store.data.provider = .openrouter
                        store.data.baseURL = AIProvider.openrouter.defaultBaseURL
                        store.data.model = AIProvider.openrouter.defaultModel
                    }
                }

            HStack(spacing: 10) {
                Button {
                    Keychain.saveAPIKey(apiKey)
                    keyStatus = apiKey.isEmpty ? "Key removed." : "Key saved on this iPhone."
                } label: {
                    Text("Save key")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Palette.paper)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(Palette.green))
                }

                Button {
                    testKey()
                } label: {
                    HStack(spacing: 6) {
                        if isTesting {
                            ProgressView().scaleEffect(0.7)
                        }
                        Text(isTesting ? "Testing…" : "Test key")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Palette.green)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Palette.greenSoft))
                }
                .disabled(isTesting || apiKey.isEmpty)

                Spacer()
            }

            if let keyStatus {
                Text(keyStatus)
                    .font(.caption2)
                    .foregroundStyle(Palette.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider().overlay(Palette.hairline)

            HStack {
                Text("Model")
                    .font(.subheadline)
                    .foregroundStyle(Palette.inkSoft)
                Spacer()
                TextField(provider.defaultModel, text: Binding(
                    get: { store.data.model },
                    set: { store.data.model = $0 }
                ))
                .multilineTextAlignment(.trailing)
                .font(.system(size: 14, design: .monospaced))
                .foregroundStyle(Palette.ink)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            }

            if provider == .custom {
                Divider().overlay(Palette.hairline)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Base URL")
                        .font(.caption)
                        .foregroundStyle(Palette.inkSoft)
                    TextField("https://host/v1", text: Binding(
                        get: { store.data.baseURL },
                        set: { store.data.baseURL = $0 }
                    ))
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(Palette.ink)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                }
            } else {
                Text("Endpoint: \(store.data.baseURL)/chat/completions")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Palette.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card()
    }

    // MARK: - Data

    private var dataCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(text: "Your data")

            Text("Everything lives in this app on this iPhone. Nothing is uploaded except the meal you send to OpenAI.")
                .font(.caption)
                .foregroundStyle(Palette.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            rowButton(title: "Export backup", symbol: "square.and.arrow.up") {
                exportBackup()
            }

            Divider().overlay(Palette.hairline)

            rowButton(title: "Restore from backup", symbol: "square.and.arrow.down") {
                showImport = true
            }

            Divider().overlay(Palette.hairline)

            rowButton(title: "Erase all data", symbol: "trash", tint: Palette.orange) {
                showReset = true
            }
        }
        .card()
    }

    private func rowButton(title: String, symbol: String, tint: Color = Palette.ink, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(tint == Palette.ink ? Palette.green : tint)
                    .frame(width: 22)
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(tint)
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel(text: "About")
            Text("Macro 1.0")
                .font(.subheadline)
                .foregroundStyle(Palette.ink)
            Text("A personal food tracker. Barcode data comes from Open Food Facts.")
                .font(.caption)
                .foregroundStyle(Palette.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
    }

    // MARK: - Actions

    private func exportBackup() {
        guard let data = store.encodedData() else {
            message = "Couldn't build the backup file."
            return
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("macro-backup.json")
        do {
            try data.write(to: url, options: .atomic)
            shareItems = [url]
            showShare = true
        } catch {
            message = "Couldn't write the backup file."
        }
    }

    private func importBackup(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                let raw = try Data(contentsOf: url)
                let decoder = JSONDecoder()
                decoder.dateDecodingStrategy = .iso8601
                let decoded = try decoder.decode(AppData.self, from: raw)
                store.replaceAll(with: decoded)
                message = "Backup restored."
            } catch {
                message = "That file didn't look like a Macro backup."
            }
        case .failure:
            break
        }
    }

    private func testKey() {
        isTesting = true
        keyStatus = nil
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)

        Task {
            do {
                let items = try await OpenAIService.analyze(
                    text: "one medium banana",
                    image: nil,
                    apiKey: key,
                    model: store.data.model,
                    baseURL: store.data.baseURL,
                    provider: store.data.provider
                )
                await MainActor.run {
                    let summary = items.first.map { "\($0.name), \(Int($0.calories.rounded())) kcal" } ?? "no items"
                    keyStatus = "Working. Sample: \(summary)."
                    Keychain.saveAPIKey(key)
                    isTesting = false
                }
            } catch {
                await MainActor.run {
                    keyStatus = error.localizedDescription
                    isTesting = false
                }
            }
        }
    }
}
