import SwiftUI
import UIKit

// MARK: - Calorie ring

struct CalorieRing: View {
    var consumed: Double
    var goal: Double
    var size: CGFloat = 138

    private var progress: Double {
        guard goal > 0 else { return 0 }
        return min(consumed / goal, 1)
    }

    private var isOver: Bool {
        goal > 0 && consumed > goal
    }

    private var remaining: Double {
        max(goal - consumed, 0)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Palette.track, style: StrokeStyle(lineWidth: 15, lineCap: .round))

            Circle()
                .trim(from: 0, to: max(progress, 0.0001))
                .stroke(
                    isOver ? AnyShapeStyle(Palette.orange) : AnyShapeStyle(Palette.green),
                    style: StrokeStyle(lineWidth: 15, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))

            VStack(spacing: 1) {
                Text("\(Int(remaining.rounded()))")
                    .font(.system(size: 32, weight: .semibold, design: .serif))
                    .foregroundStyle(Palette.ink)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text(isOver ? "kcal over" : "kcal left")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Palette.inkSoft)
            }
            .padding(.horizontal, 14)
        }
        .frame(width: size, height: size)
        .animation(.easeInOut(duration: 0.3), value: progress)
    }
}

// MARK: - Macro row

struct MacroRow: View {
    var title: String
    var value: Double
    var goal: Double
    var color: Color

    private var fraction: Double {
        guard goal > 0 else { return 0 }
        return min(value / goal, 1)
    }

    var body: some View {
        VStack(spacing: 7) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                Spacer()
                Text("\(Int(value.rounded()))")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                Text("/ \(Int(goal.rounded())) g")
                    .font(.subheadline)
                    .foregroundStyle(Palette.inkSoft)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.track)
                    Capsule()
                        .fill(color)
                        .frame(width: max(geo.size.width * fraction, value > 0 ? 6 : 0))
                }
            }
            .frame(height: 8)
        }
    }
}

// MARK: - Photo capture

struct CameraPicker: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    @Environment(\.presentationMode) private var presentationMode

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.delegate = context.coordinator
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        picker.allowsEditing = false
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onImage: onImage, dismiss: { presentationMode.wrappedValue.dismiss() })
    }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onImage: (UIImage) -> Void
        let dismiss: () -> Void

        init(onImage: @escaping (UIImage) -> Void, dismiss: @escaping () -> Void) {
            self.onImage = onImage
            self.dismiss = dismiss
        }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                onImage(image)
            }
            dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            dismiss()
        }
    }
}

// MARK: - Share sheet

struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - Small pieces

struct EmptyHint: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(Palette.green)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.ink)
            Text(message)
                .font(.footnote)
                .foregroundStyle(Palette.inkSoft)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
    }
}

struct NumberField: View {
    let label: String
    let unit: String
    @Binding var value: Double
    var fractionDigits: Int = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(Palette.inkSoft)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                TextField("0", value: $value, format: .number.precision(.fractionLength(0...fractionDigits)))
                    .keyboardType(.decimalPad)
                    .font(.system(size: 20, weight: .semibold, design: .serif))
                    .foregroundStyle(Palette.ink)
                    .textFieldStyle(.plain)
                Text(unit)
                    .font(.caption)
                    .foregroundStyle(Palette.inkSoft)
            }
        }
    }
}
