import Foundation
import WatchConnectivity
import WatchKit

@MainActor
final class WatchModel: NSObject, ObservableObject {
    @Published var snapshot: WatchSnapshot?
    @Published var isReachable = false
    @Published var lastAdded: String?

    private var session: WCSession? {
        WCSession.isSupported() ? WCSession.default : nil
    }

    func start() {
        guard let session else { return }
        session.delegate = self
        session.activate()
        loadCachedContext()
    }

    func refresh() {
        guard let session, session.activationState == .activated else { return }
        isReachable = session.isReachable

        guard session.isReachable else {
            loadCachedContext()
            return
        }

        session.sendMessage(["refresh": true], replyHandler: { reply in
            guard let data = reply["snapshot"] as? Data,
                  let decoded = try? JSONDecoder().decode(WatchSnapshot.self, from: data) else { return }
            Task { @MainActor in self.snapshot = decoded }
        }, errorHandler: { _ in
            Task { @MainActor in self.loadCachedContext() }
        })
    }

    func add(_ food: WatchFood) {
        guard let session, session.activationState == .activated else { return }
        guard let data = try? JSONEncoder().encode(food) else { return }
        let payload: [String: Any] = ["add": data]

        if session.isReachable {
            session.sendMessage(payload, replyHandler: { _ in
                Task { @MainActor in
                    self.confirm(food.name)
                }
            }, errorHandler: { _ in
                session.transferUserInfo(payload)
                Task { @MainActor in self.confirm(food.name) }
            })
        } else {
            session.transferUserInfo(payload)
            confirm(food.name)
        }
    }

    private func confirm(_ name: String) {
        lastAdded = name
        WKInterfaceDevice.current().play(.success)
        refresh()

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            if self.lastAdded == name { self.lastAdded = nil }
        }
    }

    private func loadCachedContext() {
        guard let session else { return }
        guard let data = session.receivedApplicationContext["snapshot"] as? Data,
              let decoded = try? JSONDecoder().decode(WatchSnapshot.self, from: data) else { return }
        snapshot = decoded
    }
}

extension WatchModel: WCSessionDelegate {
    nonisolated func session(_ session: WCSession,
                             activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        Task { @MainActor in
            self.isReachable = session.isReachable
            self.loadCachedContext()
            self.refresh()
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        guard let data = applicationContext["snapshot"] as? Data,
              let decoded = try? JSONDecoder().decode(WatchSnapshot.self, from: data) else { return }
        Task { @MainActor in self.snapshot = decoded }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in
            self.isReachable = session.isReachable
            if session.isReachable { self.refresh() }
        }
    }
}
