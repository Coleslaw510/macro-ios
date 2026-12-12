import Foundation
import WatchConnectivity

/// Keeps the paired watch fed with today's numbers and accepts quick-log
/// requests from it.
@MainActor
final class WatchSync: NSObject {
    static let shared = WatchSync()

    private weak var store: AppStore?
    private var started = false

    private var session: WCSession? {
        WCSession.isSupported() ? WCSession.default : nil
    }

    func start(store: AppStore) {
        self.store = store
        guard let session else { return }
        if !started {
            session.delegate = self
            session.activate()
            started = true
        }
        push()
    }

    func push() {
        guard let store, let session, session.activationState == .activated else { return }
        guard let data = try? JSONEncoder().encode(store.watchSnapshot()) else { return }

        do {
            try session.updateApplicationContext(["snapshot": data])
        } catch {
            // The watch will pick up the next change instead.
        }
    }

    fileprivate func applyAdd(_ data: Data) -> Bool {
        guard let store,
              let food = try? JSONDecoder().decode(WatchFood.self, from: data) else { return false }

        let entry = FoodEntry(
            name: food.name,
            serving: food.serving,
            quantity: 1,
            calories: food.calories,
            protein: food.protein,
            fat: food.fat,
            carbs: food.carbs,
            meal: MealType.current,
            date: Date(),
            source: .manual
        )
        store.add(entry)
        return true
    }

    fileprivate func snapshotData() -> Data? {
        guard let store else { return nil }
        return try? JSONEncoder().encode(store.watchSnapshot())
    }
}

extension WatchSync: WCSessionDelegate {
    nonisolated func session(_ session: WCSession,
                             activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        Task { @MainActor in self.push() }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    nonisolated func session(_ session: WCSession,
                             didReceiveMessage message: [String: Any],
                             replyHandler: @escaping ([String: Any]) -> Void) {
        Task { @MainActor in
            var reply: [String: Any] = ["ok": false]

            if let data = message["add"] as? Data {
                reply["ok"] = self.applyAdd(data)
            }

            if message["refresh"] != nil, let snapshot = self.snapshotData() {
                reply["snapshot"] = snapshot
            }

            self.push()
            replyHandler(reply)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        guard let data = userInfo["add"] as? Data else { return }
        Task { @MainActor in
            _ = self.applyAdd(data)
            self.push()
        }
    }
}

extension AppStore {
    func watchSnapshot() -> WatchSnapshot {
        let today = totals(on: Date())
        let goals = data.goals

        let recents = recentFoods(limit: 5).map { entry in
            WatchFood(
                id: entry.id,
                name: entry.name,
                serving: entry.serving,
                calories: entry.totals.calories,
                protein: entry.totals.protein,
                fat: entry.totals.fat,
                carbs: entry.totals.carbs
            )
        }

        return WatchSnapshot(
            updated: Date(),
            consumed: WatchMacros(
                calories: today.calories,
                protein: today.protein,
                fat: today.fat,
                carbs: today.carbs
            ),
            goals: WatchMacros(
                calories: goals.calories,
                protein: goals.protein,
                fat: goals.fat,
                carbs: goals.carbs
            ),
            streak: streak,
            recents: recents
        )
    }
}
