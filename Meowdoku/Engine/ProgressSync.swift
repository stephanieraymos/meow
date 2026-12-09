import Foundation

/// The syncable slice of progress (device settings like theme/palette stay local).
struct ProgressSnapshot: Codable, Equatable {
    var levelStars: [Int: Int]
    var levelBestTimes: [Int: Double]
    var dailyStreak: Int
    var dailyBestStreak: Int
    var lastDailyKey: String?
    var dailySolved: [String: Bool]
    var timeAttackBest: [Int: Double]
    var totalWins: Int
    var totalGames: Int
    var totalScore: Int
}

/// Fetch → merge → push, one flight per player. Overlapping calls join the flight
/// already running, nothing is pushed unless the fetch succeeded, and a result
/// that lands after the identity changed is dropped.
@MainActor
final class ProgressSync {
    private let currentID: () -> String?
    private let fetch: (String) async throws -> ProgressSnapshot?
    private let merge: (ProgressSnapshot) -> Void
    private let snapshot: () -> ProgressSnapshot
    private let push: (String, ProgressSnapshot) async throws -> Void
    private var flights: [String: Task<Void, Never>] = [:]

    init(currentID: @escaping () -> String?,
         fetch: @escaping (String) async throws -> ProgressSnapshot?,
         merge: @escaping (ProgressSnapshot) -> Void,
         snapshot: @escaping () -> ProgressSnapshot,
         push: @escaping (String, ProgressSnapshot) async throws -> Void) {
        self.currentID = currentID
        self.fetch = fetch
        self.merge = merge
        self.snapshot = snapshot
        self.push = push
    }

    func run() async {
        guard let pid = currentID() else { return }
        if let flight = flights[pid] { return await flight.value }
        let flight = Task {
            await perform(pid)
            flights[pid] = nil
        }
        flights[pid] = flight
        await flight.value
    }

    /// Silent on failure: this is a background sync, and the next one retries.
    private func perform(_ pid: String) async {
        do {
            let remote = try await fetch(pid)
            guard currentID() == pid else { return }
            if let remote { merge(remote) }
            var sent = snapshot()
            try await push(pid, sent)
            // Progress earned while the push was out (its caller joined this
            // flight) still has to go up.
            while currentID() == pid, snapshot() != sent {
                sent = snapshot()
                try await push(pid, sent)
            }
        } catch {}
    }
}
