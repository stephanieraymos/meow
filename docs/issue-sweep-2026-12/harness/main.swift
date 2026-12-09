import Foundation

final class Mock: URLProtocol {
    nonisolated(unsafe) static var handler: (URLRequest) -> (Int, String, [String: String])? = { _ in nil }
    nonisolated(unsafe) static var log: [String] = []
    override class func canInit(with r: URLRequest) -> Bool { true }
    override class func canonicalRequest(for r: URLRequest) -> URLRequest { r }
    override func startLoading() {
        Mock.log.append(request.httpMethod!)
        guard let (code, body, headers) = Mock.handler(request) else {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet)); return
        }
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: code, httpVersion: nil, headerFields: headers)!, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}
URLProtocol.registerClass(Mock.self)
var failures = 0
func check(_ name: String, _ ok: Bool) { print(ok ? "PASS" : "FAIL", name); if !ok { failures += 1 } }
func snap(_ n: Int) -> ProgressSnapshot {
    ProgressSnapshot(levelStars: [1: 3], levelBestTimes: [1: 4], dailyStreak: 0, dailyBestStreak: 0, lastDailyKey: nil, dailySolved: ["2026-01-01": true], timeAttackBest: [:], totalWins: n, totalGames: n, totalScore: n)
}

@MainActor final class World {
    var id: String? = "A"; var local = snap(1); var merged = 0
    lazy var sync = ProgressSync(
        currentID: { [unowned self] in id },
        fetch: { try await MeowAPI.fetchProgress(playerId: $0) },
        merge: { [unowned self] _ in merged += 1 },
        snapshot: { [unowned self] in local },
        push: { try await MeowAPI.pushProgress(playerId: $0, snapshot: $1) })
}

@MainActor func run() async {
    let row = "[{\"data\":" + String(data: try! JSONEncoder().encode(snap(5)), encoding: .utf8)! + "}]"
    func scenario(_ name: String, get: (Int, String)?, expect: [String], merged: Int) async {
        Mock.log = []
        Mock.handler = { r in r.httpMethod == "GET" ? get.map { ($0.0, $0.1, [:]) } : (201, "", [:]) }
        let w = World(); await w.sync.run()
        check("\(name): \(Mock.log) merged=\(w.merged)", Mock.log == expect && w.merged == merged)
    }
    await scenario("AC2 transport failure, no push", get: nil, expect: ["GET"], merged: 0)
    await scenario("AC2 non-2xx, no push", get: (500, "boom"), expect: ["GET"], merged: 0)
    await scenario("AC2 decode failure, no push", get: (200, "[{\"data\":{\"x\":1}}]"), expect: ["GET"], merged: 0)
    await scenario("AC2 no row, pushes", get: (200, "[]"), expect: ["GET", "POST"], merged: 0)
    await scenario("AC2 row round-trips, merges and pushes", get: (200, row), expect: ["GET", "POST"], merged: 1)

    Mock.handler = { _ in (403, "denied", [:]) }
    do { try await MeowAPI.pushProgress(playerId: "A", snapshot: snap(1)); check("AC2 push throws on 403", false) } catch { check("AC2 push throws on 403", true) }
    do { try await MeowAPI.offerRematch(id: "m", name: "n"); check("AC4 offer throws", false) } catch { check("AC4 offer throws", true) }
    do { try await MeowAPI.updateProgress(id: "m", role: .host, progress: 1); check("AC4 progress throws", false) } catch { check("AC4 progress throws", true) }

    // AC3 overlap
    Mock.log = []; Mock.handler = { r in r.httpMethod == "GET" ? (200, row, [:]) : (201, "", [:]) }
    var w = World()
    async let a: Void = w.sync.run(); async let b: Void = w.sync.run(); async let c: Void = w.sync.run()
    _ = await (a, b, c)
    check("AC3 three overlapping calls -> \(Mock.log)", Mock.log == ["GET", "POST"] && w.merged == 1)
    Mock.log = []; await w.sync.run()
    check("AC3 later call runs again", Mock.log == ["GET", "POST"])

    // AC3 identity change mid-fetch
    Mock.log = []; Mock.handler = { r in Thread.sleep(forTimeInterval: 0.2); return r.httpMethod == "GET" ? (200, row, [:]) : (201, "", [:]) }
    w = World()
    let t = Task { await w.sync.run() }
    try? await Task.sleep(nanoseconds: 50_000_000); w.id = "B"; await t.value
    check("AC3 stale result dropped: \(Mock.log) merged=\(w.merged)", Mock.log == ["GET"] && w.merged == 0)

    // progress earned during push still goes up
    Mock.log = []; w = World()
    let u = Task { await w.sync.run() }
    try? await Task.sleep(nanoseconds: 300_000_000); w.local = snap(2); await u.value
    check("AC3 change during push re-pushed: \(Mock.log)", Mock.log == ["GET", "POST", "POST"])

    // AC4 claim
    let pending = PendingClaim(id: "m", round: 0, winner: "me", reason: "solved", aliveField: nil, alive: true)
    func claim() async -> (winner: String, reason: String?)? {
        Mock.log = []
        return await MeowAPI.settleResult(pending, retryDelay: 1000)
    }
    func match(_ winner: String) -> String {
        "[{\"id\":\"m\",\"code\":\"AB\",\"size\":8,\"seed\":1,\"status\":\"finished\",\"host_name\":\"me\",\"winner\":\"\(winner)\",\"end_reason\":\"solved\",\"host_progress\":0,\"guest_progress\":0,\"host_alive\":true,\"guest_alive\":true,\"rematch_round\":0}]"
    }
    Mock.handler = { _ in nil }
    var r = await claim()
    check("AC4 offline claim: 3 tries, nil \(Mock.log)", r == nil && Mock.log.count == 3)
    Mock.handler = { q in q.httpMethod == "PATCH" ? (200, "[]", [:]) : (200, match("me"), [:]) }
    r = await claim(); check("AC4 refused claim reads back my own win", r?.winner == "me")
    Mock.handler = { q in q.httpMethod == "PATCH" ? (200, "[]", [:]) : (200, match("opp"), [:]) }
    r = await claim(); check("AC4 real opponent win", r?.winner == "opp")
    nonisolated(unsafe) var n = 0
    Mock.handler = { _ in n += 1; return n == 1 ? (500, "", [:]) : (200, match("me"), [:]) }
    r = await claim(); check("AC4 retry succeeds", r?.winner == "me" && Mock.log == ["PATCH", "PATCH"])

    // AC4 re-send after an unreachable claim
    func server(_ status: String, _ winner: String?, _ round: Int) -> Match {
        Match(id: "m", code: "AB", size: 8, seed: 1, status: status, hostName: "me", winner: winner,
              hostProgress: 0, guestProgress: 0, hostAlive: true, guestAlive: true, rematchRound: round)
    }
    check("AC4 re-send when server has no result", pending.isUndelivered(in: server("playing", nil, 0)))
    check("AC4 no re-send once decided", !pending.isUndelivered(in: server("finished", "opp", 0)))
    check("AC4 no re-send on a later round", !pending.isUndelivered(in: server("playing", nil, 1)))
    Mock.handler = { _ in nil }
    r = await claim()
    nonisolated(unsafe) var sentURL = ""
    Mock.handler = { q in sentURL = q.url!.query!; return (200, match("me"), [:]) }
    r = await claim()
    check("AC4 re-sent claim delivers my solve, filtered by round", r?.winner == "me" && r?.reason == "solved" && Mock.log == ["PATCH"] && sentURL.contains("rematch_round=eq.0"))

    // AC1
    Mock.log = []; Mock.handler = { q in (200, "", ["Content-Range": q.url!.query!.contains("winner_id=eq.a") ? "0-999/1234" : "*/0"]) }
    let rv = try? await MeowAPI.fetchRivalry(a: "a", b: "b")
    check("AC1 counts from Content-Range \(Mock.log)", rv?.aWins == 1234 && rv?.bWins == 0 && Mock.log == ["HEAD", "HEAD"])
}
await run()
print("failures:", failures)
