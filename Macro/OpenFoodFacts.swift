import Foundation

struct OFFProduct {
    var barcode: String
    var name: String
    var brand: String?
    var serving: String
    var calories: Double
    var protein: Double
    var fat: Double
    var carbs: Double
}

enum OFFError: LocalizedError {
    case notFound
    case network

    var errorDescription: String? {
        switch self {
        case .notFound:
            return "That barcode isn't in the Open Food Facts database yet. You can type the nutrition in yourself."
        case .network:
            return "Couldn't reach Open Food Facts. Check your connection and try again."
        }
    }
}

enum OpenFoodFacts {
    static func lookup(_ barcode: String) async throws -> OFFProduct {
        let code = barcode.trimmingCharacters(in: .whitespacesAndNewlines)
        let fields = "product_name,brands,serving_size,nutriments"
        guard let url = URL(string: "https://world.openfoodfacts.org/api/v2/product/\(code).json?fields=\(fields)") else {
            throw OFFError.network
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue("Macro/1.0 (personal food tracker)", forHTTPHeaderField: "User-Agent")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw OFFError.network
        }

        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw OFFError.network
        }

        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let status = root["status"] as? Int, status == 1,
              let product = root["product"] as? [String: Any] else {
            throw OFFError.notFound
        }

        let nutriments = product["nutriments"] as? [String: Any] ?? [:]

        func number(_ key: String) -> Double? {
            guard let raw = nutriments[key] else { return nil }
            if let value = raw as? Double { return value }
            if let value = raw as? Int { return Double(value) }
            if let value = raw as? String { return Double(value) }
            return nil
        }

        let usesServing = number("energy-kcal_serving") != nil
        let suffix = usesServing ? "_serving" : "_100g"

        var kcal = number("energy-kcal\(suffix)") ?? number("energy-kcal") ?? 0
        if kcal == 0, let kilojoules = number("energy\(suffix)") ?? number("energy") {
            kcal = kilojoules / 4.184
        }

        let protein = number("proteins\(suffix)") ?? number("proteins") ?? 0
        let fat = number("fat\(suffix)") ?? number("fat") ?? 0
        let carbs = number("carbohydrates\(suffix)") ?? number("carbohydrates") ?? 0

        guard kcal > 0 || protein > 0 || fat > 0 || carbs > 0 else {
            throw OFFError.notFound
        }

        var productName = (product["product_name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if productName.isEmpty {
            productName = "Scanned item"
        }

        var brandName: String?
        if let brands = product["brands"] as? String, !brands.isEmpty {
            brandName = brands.split(separator: ",").first.map { $0.trimmingCharacters(in: .whitespaces) }
        }

        var servingText = "100 g"
        if usesServing, let size = product["serving_size"] as? String, !size.isEmpty {
            servingText = size
        }

        return OFFProduct(
            barcode: code,
            name: productName.capitalized,
            brand: brandName,
            serving: servingText,
            calories: (kcal * 10).rounded() / 10,
            protein: (protein * 10).rounded() / 10,
            fat: (fat * 10).rounded() / 10,
            carbs: (carbs * 10).rounded() / 10
        )
    }
}
