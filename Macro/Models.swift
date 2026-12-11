import Foundation

// MARK: - Meals

enum MealType: String, Codable, CaseIterable, Identifiable {
    case breakfast, lunch, dinner, snack

    var id: String { rawValue }

    var title: String {
        switch self {
        case .breakfast: return "Breakfast"
        case .lunch: return "Lunch"
        case .dinner: return "Dinner"
        case .snack: return "Snacks"
        }
    }

    var symbol: String {
        switch self {
        case .breakfast: return "sunrise"
        case .lunch: return "sun.max"
        case .dinner: return "moon.stars"
        case .snack: return "carrot"
        }
    }

    static func forHour(_ hour: Int) -> MealType {
        switch hour {
        case 4..<11: return .breakfast
        case 11..<16: return .lunch
        case 16..<22: return .dinner
        default: return .snack
        }
    }

    static var current: MealType {
        forHour(Calendar.current.component(.hour, from: Date()))
    }
}

enum EntrySource: String, Codable, Hashable {
    case manual, barcode, ai
}

// MARK: - Macros

struct Macros: Equatable, Hashable {
    var calories: Double = 0
    var protein: Double = 0
    var fat: Double = 0
    var carbs: Double = 0

    static let zero = Macros()

    static func + (lhs: Macros, rhs: Macros) -> Macros {
        Macros(calories: lhs.calories + rhs.calories,
               protein: lhs.protein + rhs.protein,
               fat: lhs.fat + rhs.fat,
               carbs: lhs.carbs + rhs.carbs)
    }

    static func * (lhs: Macros, rhs: Double) -> Macros {
        Macros(calories: lhs.calories * rhs,
               protein: lhs.protein * rhs,
               fat: lhs.fat * rhs,
               carbs: lhs.carbs * rhs)
    }

    var isEmpty: Bool {
        calories == 0 && protein == 0 && fat == 0 && carbs == 0
    }
}

// MARK: - Entries

struct FoodEntry: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var brand: String?
    var serving: String = ""
    var quantity: Double = 1
    var calories: Double = 0
    var protein: Double = 0
    var fat: Double = 0
    var carbs: Double = 0
    var meal: MealType = .snack
    var date: Date = Date()
    var createdAt: Date = Date()
    var source: EntrySource = .manual

    var perServing: Macros {
        Macros(calories: calories, protein: protein, fat: fat, carbs: carbs)
    }

    var totals: Macros {
        perServing * quantity
    }

    var subtitle: String {
        var parts: [String] = []
        if let brand, !brand.isEmpty { parts.append(brand) }
        if !serving.isEmpty {
            parts.append(quantity == 1 ? serving : "\(formatQuantity(quantity)) × \(serving)")
        }
        return parts.joined(separator: " · ")
    }

    private func formatQuantity(_ value: Double) -> String {
        if value == value.rounded() { return String(Int(value)) }
        return String(format: "%.1f", value)
    }
}

struct WeightEntry: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var date: Date
    var weightKg: Double
}

struct Goals: Codable, Equatable {
    var calories: Double = 2200
    var protein: Double = 150
    var fat: Double = 70
    var carbs: Double = 230
}

// MARK: - AI provider

enum AIProvider: String, Codable, CaseIterable, Identifiable {
    case openai, openrouter, custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .openai: return "OpenAI"
        case .openrouter: return "OpenRouter"
        case .custom: return "Custom"
        }
    }

    var defaultBaseURL: String {
        switch self {
        case .openai: return "https://api.openai.com/v1"
        case .openrouter: return "https://openrouter.ai/api/v1"
        case .custom: return "https://api.openai.com/v1"
        }
    }

    var defaultModel: String {
        switch self {
        case .openai: return "gpt-4o-mini"
        case .openrouter: return "openai/gpt-4o-mini"
        case .custom: return "gpt-4o-mini"
        }
    }

    var keyHint: String {
        switch self {
        case .openai: return "sk-…"
        case .openrouter: return "sk-or-v1-…"
        case .custom: return "your key"
        }
    }
}

// MARK: - Persisted state

struct AppData: Codable {
    var goals: Goals = Goals()
    var entries: [FoodEntry] = []
    var weights: [WeightEntry] = []
    var usesPounds: Bool = true
    var model: String = "gpt-4o-mini"
    var provider: AIProvider = .openai
    var baseURL: String = "https://api.openai.com/v1"
    var hasSeenIntro: Bool = false

    init() {}

    init(goals: Goals = Goals(),
         entries: [FoodEntry] = [],
         weights: [WeightEntry] = [],
         usesPounds: Bool = true,
         model: String = "gpt-4o-mini",
         provider: AIProvider = .openai,
         baseURL: String = "https://api.openai.com/v1",
         hasSeenIntro: Bool = false) {
        self.goals = goals
        self.entries = entries
        self.weights = weights
        self.usesPounds = usesPounds
        self.model = model
        self.provider = provider
        self.baseURL = baseURL
        self.hasSeenIntro = hasSeenIntro
    }

    enum CodingKeys: String, CodingKey {
        case goals, entries, weights, usesPounds, model, provider, baseURL, hasSeenIntro
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        goals = try container.decodeIfPresent(Goals.self, forKey: .goals) ?? Goals()
        entries = try container.decodeIfPresent([FoodEntry].self, forKey: .entries) ?? []
        weights = try container.decodeIfPresent([WeightEntry].self, forKey: .weights) ?? []
        usesPounds = try container.decodeIfPresent(Bool.self, forKey: .usesPounds) ?? true
        model = try container.decodeIfPresent(String.self, forKey: .model) ?? "gpt-4o-mini"
        provider = try container.decodeIfPresent(AIProvider.self, forKey: .provider) ?? .openai
        baseURL = try container.decodeIfPresent(String.self, forKey: .baseURL) ?? provider.defaultBaseURL
        hasSeenIntro = try container.decodeIfPresent(Bool.self, forKey: .hasSeenIntro) ?? false
    }
}

// MARK: - Chart helpers

struct DayStat: Identifiable {
    var id: Date { day }
    let day: Date
    let macros: Macros
}

struct WeightPoint: Identifiable {
    let id: UUID
    let date: Date
    let value: Double
}

struct DayBox: Identifiable {
    let id: Date
}
