import Foundation

let flowKind = "PowerSankey.Branches.Flow"
let refreshURL = URL(string: "powersankeybranches://refresh")!

// Explicit dates make both the timeline and the event budget testable offline.
struct SnapshotSchedule {
    static let staleAfter: TimeInterval = 5 * 60
    static let normalInterval: TimeInterval = 15 * 60
    let markStale: Date?
    let reloadAfter: Date
    let alreadyStale: Bool

    init(_ reading: Power, now: Date) {
        let age = reading.stamp.map { now.timeIntervalSince($0) }
        let valid = reading.system != nil && (age ?? -1) >= 0
        alreadyStale = reading.system != nil && (!valid || (age ?? 0) >= Self.staleAfter)
        let retry = !valid || alreadyStale || reading.switching
        reloadAfter = now.addingTimeInterval(retry ? Self.staleAfter : Self.normalInterval)
        // An additional entry changes only the age indicator. Never predict watts.
        markStale = valid && !alreadyStale ? reading.stamp?.addingTimeInterval(Self.staleAfter) : nil
    }
}

struct RefreshPolicy {
    enum Reason: String { case loadUp, loadDown, powerSource, wake }
    static let minimumGap: TimeInterval = 10 * 60
    static let limit = 8
    static let day: TimeInterval = 24 * 3600
    private(set) var requests: [Date]
    private var reference: Power?
    private var pending: (reason: Reason, first: Date, last: Date)?
    private var lastServed: Date?

    init(requests: [Date] = []) { self.requests = requests }

    mutating func served(_ value: Power) {
        guard let date = value.stamp, date >= (lastServed ?? .distantPast) else { return }
        lastServed = date
        pending = nil
        reference = value.system != nil && !value.switching ? value : nil
    }

    mutating func pause() { pending = nil }

    mutating func available(at now: Date) -> Bool {
        requests.removeAll { now.timeIntervalSince($0) >= Self.day || $0 > now }
        return requests.count < Self.limit
            && now.timeIntervalSince(requests.max() ?? .distantPast) >= Self.minimumGap
            && now.timeIntervalSince(lastServed ?? .distantPast) >= 120
    }

    mutating func observe(_ value: Power, at now: Date, waking: Bool = false) -> Reason? {
        guard let stamp = value.stamp, (0...10).contains(now.timeIntervalSince(stamp)),
              let watts = value.system, watts >= 0, !value.switching else {
            pending = nil
            return nil
        }
        guard let previous = reference, let baseline = previous.system else {
            reference = value
            return nil
        }
        guard available(at: now) else {
            pending = nil
            return nil
        }
        let reason: Reason
        if waking, let served = lastServed, now.timeIntervalSince(served) >= SnapshotSchedule.staleAfter {
            reason = .wake
        } else if let old = previous.metrics["plugged"], let new = value.metrics["plugged"], old != new {
            reason = .powerSource
        } else if abs(watts - baseline) >= max(8, min(watts, baseline) * 0.4) {
            reason = watts > baseline ? .loadUp : .loadDown
        } else {
            pending = nil
            return nil
        }
        if reason != .wake {
            guard let prior = pending, prior.reason == reason, (0...150).contains(stamp.timeIntervalSince(prior.last)) else {
                pending = (reason, stamp, stamp)
                return nil
            }
            pending = (reason, prior.first, stamp)
            guard stamp.timeIntervalSince(prior.first) >= 15 else { return nil }
        }
        // Treat a deferred request as spent. Do not keep requesting the same change.
        requests.append(now)
        pending = nil
        reference = value
        return reason
    }
}
