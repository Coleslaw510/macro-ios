import Foundation
import SwiftUI

@MainActor
final class AppStore: ObservableObject {
    @Published var data: AppData {
        didSet { save() }
    }

    init() {
        if let loaded = Self.loadFromDisk() {
            data = loaded
        } else {
            data = AppData()
        }
    }

    // MARK: - Persistence

    private static var fileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("macro-data.json")
    }

    private static func loadFromDisk() -> AppData? {
        guard let raw = try? Data(contentsOf: fileURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(AppData.self, from: raw)
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let raw = try? encoder.encode(data) else { return }
        try? raw.write(to: Self.fileURL, options: .atomic)
        WatchSync.shared.push()
    }

    func encodedData() -> Data? {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try? encoder.encode(data)
    }

    func replaceAll(with newData: AppData) {
        data = newData
    }

    // MARK: - Entries

    func entries(on day: Date) -> [FoodEntry] {
        let calendar = Calendar.current
        return data.entries
            .filter { calendar.isDate($0.date, inSameDayAs: day) }
            .sorted { $0.createdAt < $1.createdAt }
    }

    func totals(on day: Date) -> Macros {
        entries(on: day).reduce(Macros.zero) { $0 + $1.totals }
    }

    func add(_ entry: FoodEntry) {
        data.entries.append(entry)
    }

    func update(_ entry: FoodEntry) {
        if let index = data.entries.firstIndex(where: { $0.id == entry.id }) {
            data.entries[index] = entry
        }
    }

    func delete(_ entry: FoodEntry) {
        data.entries.removeAll { $0.id == entry.id }
    }

    func recentFoods(limit: Int = 10) -> [FoodEntry] {
        var seen = Set<String>()
        var result: [FoodEntry] = []
        for entry in data.entries.sorted(by: { $0.createdAt > $1.createdAt }) {
            let key = (entry.name + "|" + (entry.brand ?? "")).lowercased()
            if seen.contains(key) { continue }
            seen.insert(key)
            result.append(entry)
            if result.count >= limit { break }
        }
        return result
    }

    // MARK: - Weight

    var sortedWeights: [WeightEntry] {
        data.weights.sorted { $0.date < $1.date }
    }

    func addWeight(_ weight: WeightEntry) {
        let calendar = Calendar.current
        data.weights.removeAll { calendar.isDate($0.date, inSameDayAs: weight.date) }
        data.weights.append(weight)
        data.weights.sort { $0.date < $1.date }
    }

    func deleteWeight(_ weight: WeightEntry) {
        data.weights.removeAll { $0.id == weight.id }
    }

    func displayWeight(_ kg: Double) -> Double {
        data.usesPounds ? kg * 2.20462262 : kg
    }

    func kilograms(fromDisplay value: Double) -> Double {
        data.usesPounds ? value / 2.20462262 : value
    }

    var weightUnit: String {
        data.usesPounds ? "lb" : "kg"
    }

    // MARK: - Trends

    func dayStats(last days: Int) -> [DayStat] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        var stats: [DayStat] = []
        for offset in stride(from: days - 1, through: 0, by: -1) {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
            stats.append(DayStat(day: day, macros: totals(on: day)))
        }
        return stats
    }

    var streak: Int {
        let calendar = Calendar.current
        var day = calendar.startOfDay(for: Date())
        if entries(on: day).isEmpty {
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = previous
        }
        var count = 0
        while !entries(on: day).isEmpty && count < 3650 {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    func loggedDayCount(last days: Int) -> Int {
        dayStats(last: days).filter { !$0.macros.isEmpty }.count
    }
}
