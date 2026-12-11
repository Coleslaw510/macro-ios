import Foundation
import UIKit

struct AIFoodItem: Identifiable, Equatable {
    var id = UUID()
    var name: String
    var serving: String
    var calories: Double
    var protein: Double
    var fat: Double
    var carbs: Double
}

enum AIError: LocalizedError {
    case missingKey
    case decode
    case server(String)
    case network(String)

    var errorDescription: String? {
        switch self {
        case .missingKey:
            return "Add your OpenAI API key in Settings first."
        case .decode:
            return "The AI reply wasn't in the expected format. Try describing the food a little differently."
        case .server(let message):
            return message
        case .network(let message):
            return "Network problem: \(message)"
        }
    }
}

enum OpenAIService {
    static func analyze(text: String,
                        image: UIImage?,
                        apiKey: String,
                        model: String) async throws -> [AIFoodItem] {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw AIError.missingKey }

        let systemPrompt = """
        You are a nutrition estimation assistant inside a personal food log. Estimate the food the user ate and return realistic nutrition for the portion described or shown.

        Reply with JSON only, exactly in this shape:
        {"items":[{"name":"string","serving":"string","calories":0,"protein_g":0,"fat_g":0,"carbs_g":0}]}

        Rules:
        - One item per distinct food.
        - "serving" is a short human portion such as "1 cup (240 ml)", "150 g" or "1 slice".
        - calories are kcal; protein_g, fat_g and carbs_g are grams.
        - Numbers are plain numbers with no units.
        - If the photo shows several foods, list each one separately.
        - Use typical home or restaurant portions when the amount is unclear.
        - Never return commentary, only the JSON object.
        """

        var userContent: [[String: Any]] = []
        var prompt = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if prompt.isEmpty {
            prompt = "Estimate the nutrition of the food in this photo."
        }
        userContent.append(["type": "text", "text": prompt])

        if let image, let jpeg = image.resized(maxDimension: 1024).jpegData(compressionQuality: 0.7) {
            let base64 = jpeg.base64EncodedString()
            userContent.append([
                "type": "image_url",
                "image_url": ["url": "data:image/jpeg;base64,\(base64)"]
            ])
        }

        let systemMessage: [String: Any] = ["role": "system", "content": systemPrompt]
        let userMessage: [String: Any] = ["role": "user", "content": userContent]
        let body: [String: Any] = [
            "model": model.isEmpty ? "gpt-4o-mini" : model,
            "messages": [systemMessage, userMessage],
            "response_format": ["type": "json_object"]
        ]

        guard let url = URL(string: "https://api.openai.com/v1/chat/completions") else {
            throw AIError.network("Bad URL")
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 90
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw AIError.network(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else { throw AIError.decode }

        if http.statusCode != 200 {
            if http.statusCode == 401 {
                throw AIError.server("That API key was rejected. Check it in Settings.")
            }
            if let message = serverMessage(from: data) {
                throw AIError.server(message)
            }
            throw AIError.server("OpenAI returned HTTP \(http.statusCode).")
        }

        return try parse(data)
    }

    // MARK: - Parsing

    private static func serverMessage(from data: Data) -> String? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let error = root["error"] as? [String: Any],
              let message = error["message"] as? String else { return nil }
        return message
    }

    private static func parse(_ data: Data) throws -> [AIFoodItem] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = root["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any] else {
            throw AIError.decode
        }

        var content = ""
        if let text = message["content"] as? String {
            content = text
        } else if let parts = message["content"] as? [[String: Any]] {
            content = parts.compactMap { $0["text"] as? String }.joined()
        }

        guard let jsonData = content.data(using: .utf8),
              let payload = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
              let rawItems = payload["items"] as? [[String: Any]] else {
            throw AIError.decode
        }

        let items: [AIFoodItem] = rawItems.compactMap { dict in
            let name = (dict["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !name.isEmpty else { return nil }
            return AIFoodItem(
                name: name.capitalizedFirst,
                serving: (dict["serving"] as? String) ?? "",
                calories: number(dict["calories"]),
                protein: number(dict["protein_g"] ?? dict["protein"]),
                fat: number(dict["fat_g"] ?? dict["fat"]),
                carbs: number(dict["carbs_g"] ?? dict["carbs"])
            )
        }

        guard !items.isEmpty else { throw AIError.decode }
        return items
    }

    private static func number(_ raw: Any?) -> Double {
        if let value = raw as? Double { return value }
        if let value = raw as? Int { return Double(value) }
        if let value = raw as? String { return Double(value) ?? 0 }
        return 0
    }
}

extension String {
    var capitalizedFirst: String {
        guard let first else { return self }
        return first.uppercased() + dropFirst()
    }
}

extension UIImage {
    func resized(maxDimension: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxDimension, longest > 0 else { return self }
        let scale = maxDimension / longest
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
