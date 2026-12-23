import Foundation

func testFreshness() {
    let epoch = Date(timeIntervalSince1970: 1_800_000_000)
    func at(_ seconds: Double) -> Date { epoch.addingTimeInterval(seconds) }
    func power(_ seconds: Double, _ watts: Double, ac: Bool = true, switching: Bool = false) -> Power {
        Power(["system": NSNumber(value: watts), "plugged": NSNumber(value: ac),
               "sourceTransition": NSNumber(value: switching),
               "stamp": NSNumber(value: at(seconds).timeIntervalSince1970)])
    }

    let sample = power(0, 20)
    let schedule = SnapshotSchedule(sample, now: at(0.7))
    precondition(!schedule.alreadyStale && schedule.markStale == at(300))
    precondition(schedule.reloadAfter == at(900.7))
    for bad in [Power([:]), Power(["system": 12]), power(2, 12)] {
        let retry = SnapshotSchedule(bad, now: epoch)
        precondition(retry.markStale == nil && retry.reloadAfter == at(300))
    }
    let switching = SnapshotSchedule(power(0, 12, switching: true), now: epoch)
    precondition(switching.markStale == at(300) && switching.reloadAfter == at(300))
    precondition(Power([:]).stamp == nil)
    precondition(SnapshotSchedule(sample, now: at(300)).alreadyStale)
    precondition(SnapshotSchedule(Power(["system": 1]), now: epoch).alreadyStale)

    var policy = RefreshPolicy()
    policy.served(sample)
    func step(_ seconds: Double, _ watts: Double, ac: Bool = true, waking: Bool = false) -> RefreshPolicy.Reason? {
        policy.observe(power(seconds, watts, ac: ac), at: at(seconds), waking: waking)
    }
    precondition(step(45, 60) == nil && step(90, 60) == nil)
    precondition(step(135, 60) == nil && step(180, 21) == nil)  // isolated spike
    precondition(step(225, 62) == nil && step(225, 62) == nil)  // same sample twice
    precondition(step(227, 62) == nil && step(241, 65) == .loadUp)
    precondition(step(350, 20) == nil && step(395, 20) == nil)  // cooldown
    precondition(step(855, 64) == nil && step(900, 63) == nil)  // deferred reload
    precondition(step(945, 20) == nil && step(990, 20) == .loadDown)
    policy.served(power(991, 20))
    precondition(step(1600, 22, ac: false) == nil && step(1645, 22, ac: false) == .powerSource)
    policy.served(power(1646, 22, ac: false))
    precondition(step(2300, 20, ac: false, waking: true) == .wake)

    policy = RefreshPolicy()
    policy.served(sample)
    precondition(step(180, 70) == nil)
    precondition(policy.observe(power(195, 70, switching: true), at: at(195)) == nil)
    precondition(step(200, 70) == nil)
    policy.pause()
    precondition(step(230, 70) == nil)
    precondition(policy.observe(power(230, 70), at: at(250)) == nil)
    precondition(step(270, 70) == nil)
    policy.served(power(285, 70))
    precondition(step(500, 70) == nil && step(540, 70) == nil)
    precondition(policy.requests.isEmpty)
    // 24 hours of sustained alternation. Restart after each automatic request.
    policy.served(sample)
    for t in stride(from: 45, to: 86_400, by: 45) {
        let watts: Double = (t / 900).isMultiple(of: 2) ? 20 : 65
        if step(Double(t), watts) != nil {
            policy = RefreshPolicy(requests: policy.requests)
            policy.served(power(Double(t), watts))
        }
    }
    precondition(policy.requests.count == 8)
    for (a, b) in zip(policy.requests, policy.requests.dropFirst()) {
        precondition(b.timeIntervalSince(a) >= 600)
    }
    precondition(!policy.available(at: at(86_400)))
    precondition(policy.available(at: at(86_400 + 1800)))
    print("PASS timeline dates, missing data, sustained load, stale samples, source, wake, pause, cooldown and rolling 24h cap.")
}
