import SwiftUI
import AVFoundation

struct BarcodeFlowView: View {
    @EnvironmentObject private var store: AppStore

    let date: Date
    let onDone: () -> Void

    @State private var draft: FoodEntry?
    @State private var isLooking = false
    @State private var lastCode = ""
    @State private var errorText: String?
    @State private var showCodeEntry = false
    @State private var typedCode = ""
    @State private var torchOn = false

    var body: some View {
        Group {
            if let draft {
                ManualEntryView(date: date, entry: nil, draft: draft) { onDone() }
            } else {
                scanner
            }
        }
        .navigationTitle(draft == nil ? "Scan barcode" : "Confirm food")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Barcode not found", isPresented: Binding(
            get: { errorText != nil },
            set: { if !$0 { errorText = nil } }
        )) {
            Button("Enter it manually") { startBlankDraft() }
            Button("Try again", role: .cancel) {}
        } message: {
            Text(errorText ?? "")
        }
    }

    // MARK: - Scanner

    private var scanner: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            ScannerView { code in
                guard !isLooking, code != lastCode else { return }
                lookup(code)
            }
            .ignoresSafeArea()

            VStack {
                HStack {
                    Spacer()
                    Button {
                        toggleTorch()
                    } label: {
                        Image(systemName: torchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(width: 42, height: 42)
                            .background(Circle().fill(.black.opacity(0.4)))
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)

                Spacer()

                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.white.opacity(0.85), style: StrokeStyle(lineWidth: 3, dash: [16, 10]))
                    .frame(width: 285, height: 165)
                    .overlay {
                        if isLooking {
                            ProgressView()
                                .tint(.white)
                                .scaleEffect(1.3)
                        }
                    }

                Text(isLooking ? "Looking it up…" : "Point the camera at the barcode")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(.top, 14)

                Spacer()

                Button {
                    typedCode = ""
                    showCodeEntry = true
                } label: {
                    Label("Enter the numbers instead", systemImage: "keyboard")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 11)
                        .background(Capsule().fill(.black.opacity(0.45)))
                }
                .padding(.bottom, 26)
            }
        }
        .sheet(isPresented: $showCodeEntry) {
            codeEntrySheet
        }
    }

    private var codeEntrySheet: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Barcode number")
                .font(.system(size: 20, weight: .semibold, design: .serif))
                .foregroundStyle(Palette.ink)

            TextField("e.g. 0000000000000", text: $typedCode)
                .keyboardType(.numberPad)
                .font(.system(size: 22, weight: .semibold, design: .monospaced))
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 14).fill(Palette.paper))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Palette.hairline, lineWidth: 1))

            Button {
                showCodeEntry = false
                lookup(typedCode)
            } label: {
                Text("Look up")
            }
            .buttonStyle(PrimaryButtonStyle(enabled: typedCode.filter { $0.isNumber }.count >= 8))
            .disabled(typedCode.filter { $0.isNumber }.count < 8)

            Spacer()
        }
        .padding(20)
        .presentationDetents([.height(260)])
        .presentationDragIndicator(.visible)
        .background(Palette.card)
    }

    private func toggleTorch() {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }
        try? device.lockForConfiguration()
        torchOn.toggle()
        device.torchMode = torchOn ? .on : .off
        device.unlockForConfiguration()
    }

    // MARK: - Lookup

    private func lookup(_ raw: String) {
        let digits = raw.filter { $0.isNumber }
        guard digits.count >= 8 else { return }
        lastCode = digits
        isLooking = true

        Task {
            do {
                let product = try await OpenFoodFacts.lookup(digits)
                await MainActor.run {
                    draft = FoodEntry(
                        name: product.name,
                        brand: product.brand,
                        serving: product.serving,
                        quantity: 1,
                        calories: product.calories,
                        protein: product.protein,
                        fat: product.fat,
                        carbs: product.carbs,
                        meal: MealType.current,
                        date: date,
                        source: .barcode
                    )
                    isLooking = false
                }
            } catch {
                await MainActor.run {
                    errorText = (error as? LocalizedError)?.errorDescription
                        ?? "We couldn't find that product. You can still add it by hand."
                    isLooking = false
                }
            }
        }
    }

    private func startBlankDraft() {
        draft = FoodEntry(
            name: "",
            serving: "1 serving",
            quantity: 1,
            calories: 0,
            protein: 0,
            fat: 0,
            carbs: 0,
            meal: MealType.current,
            date: date,
            source: .barcode
        )
    }
}
