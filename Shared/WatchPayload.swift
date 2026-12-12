import Foundation

/// The small slice of state the watch needs. Kept Foundation-only so the same
/// file compiles into both the iOS and watchOS targets.

struct WatchMacros: Codable, Equatable {
    var calories: Double = 0
    var protein: Double = 0
    var fat: Double = 0
    var carbs: Double = 0
}

struct WatchFood: Codable, Identifiable, Equatable {
    var id: UUID
    var name: String
    var serving: String
    var calories: Double
    var protein: Double
    var fat: Double
    var carbs: Double
}

struct WatchSnapshot: Codable, Equatable {
    var updated: Date
    var consumed: WatchMacros
    var goals: WatchMacros
    var streak: Int
    var recents: [WatchFood]
}
