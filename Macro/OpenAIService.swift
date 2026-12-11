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
    case badEndpoint(String)
    case decode
    case server(String)
    case network(String)

    var errorDescription: String? {
        switch self {
        case .missingKey:
            return "Add an API key in Settings first."
        case .badEndpoint(let url):
            return "The base URL doesn't look right: \(url). It should end with /v1, for example https://openrouter.ai/api/v1."
        case .decode:
            return "The reply wasn't in the expected format. Try describing the food a little differently."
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
                        model: String,
                        baseURL: String,
                        provider: AIProvider) async throws -> [AIFoodItem] {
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
            "model": model.isEmpty ? provider.defaultModel : model,
            "messages": [systemMessage, userMessage]
        ]

        let url = try endpoint(baseURL)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 90
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")

        if provider == .openrouter {
            request.setValue("https://github.com/Coleslaw510/macro-ios", forHTTPHeaderField: "HTTP-Referer")
            request.setValue("Macro", forHTTPHeaderField: "X-Title")
        }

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
            throw AIError.server(message(for: http.statusCode,
                                         data: data,
                                         host: url.host ?? "the API",
                                         provider: provider))
        }

        return try parse(data)
    }

    // MARK: - Request helpers

    private static func endpoint(_ raw: String) throws -> URL {
        var base = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !base.isEmpty else { throw AIError.badEndpoint(raw) }
        while base.hasSuffix("/") { base.removeLast() }
        guard let url = URL(string: base + "/chat/completions") else {
            throw AIError.badEndpoint(raw)
        }
        return url
    }

    private static func message(for status: Int,
                                data: Data,
                                host: String,
                                provider: AIProvider) -> String {
        let serverText = serverMessage(from: data)

        switch status {
        case 401, 403:
            if provider == .openrouter {
                return "\(host) rejected the key. Make sure it's an OpenRouter key starting with sk-or-v1- and that it's active in your OpenRouter dashboard."
            }
            if provider == .openai {
                return "OpenAI rejected the key. Check that it starts with sk- and that the project has credit."
            }
            return "\(host) rejected the key (HTTP \(status)).\(serverText.map { " \($0)" } ?? "")"
        case 402:
            return "\(host) says there aren't enough credits on this key.\(serverText.map { " \($0)" } ?? "")"
        case 404:
            return "Model or endpoint not found. Check the model name in Settings.\(serverText.map { " \($0)" } ?? "")"
        case 429:
            return "Rate limited or out of quota.\(serverText.map { " \($0)" } ?? "")"
        default:
            if let serverText {
                return "\(host) returned HTTP \(status): \(serverText)"
            }
            return "\(host) returned HTTP \(status)."
        }
    }

    private static func serverMessage(from data: Data) -> String? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        if let error = root["error"] as? [String: Any], let message = error["message"] as? String {
            return message
        }
        if let message = root["error"] as? String {
            return message
        }
        if let message = root["message"] as? String {
            return message
        }
        return nil
    }

    // MARK: - Parsing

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

        guard let payload = extractJSON(content),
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

    /// Models occasionally wrap JSON in code fences or add a sentence around it.
    private static func extractJSON(_ text: String) -> [String: Any]? {
        let cleaned = text
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let start = cleaned.firstIndex(of: "{"),
              let end = cleaned.lastIndex(of: "}"),
              start <= end else { return nil }

        let slice = String(cleaned[start...end])
        guard let data = slice.data(using: .utf8) else { return nil }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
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
