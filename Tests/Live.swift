import Foundation
import AppIntents
import WidgetKit

// Requires the separately built sensor objects. No system refresh is requested.
@main
struct LiveTest {
    @MainActor static func main() async throws {
        let settings = FlowSettings()
        let source = PowerSource()
        func check(_ timeline: Timeline<Reading>) {
            let entries = timeline.entries
            guard entries.count == 2, let stamp = entries.first?.data.stamp,
                  entries[0].data.system != nil else {
                fatalError("No stable current reading. Check host and power source.")
            }
            precondition(entries[1].data.metrics == entries[0].data.metrics)
            precondition(!entries[0].stale && entries[1].stale)
            precondition(entries[1].date == stamp.addingTimeInterval(300))
            precondition(timeline.policy == .after(entries[0].date.addingTimeInterval(900)))
            print("PASS two entries, same measured numbers. Age at delivery \(Int(entries[0].date.timeIntervalSince(stamp)*1000)) ms, chip available \(entries[0].data.chip != nil).")
        }
        let start = ProcessInfo.processInfo.systemUptime
        let first = await source.timeline(for: settings)
        check(first)
        print("Initial provider \(Int((ProcessInfo.processInfo.systemUptime - start)*1000)) ms")
        try await Task.sleep(for: .milliseconds(1100))
        let resample = ProcessInfo.processInfo.systemUptime
        let second = await source.timeline(for: settings)
        check(second)
        precondition(second.entries[0].data.stamp! > first.entries[0].data.stamp!)
        let repeated = await source.timeline(for: settings)
        check(repeated)
        print("Second provider + immediate repeat \(Int((ProcessInfo.processInfo.systemUptime - resample)*1000)) ms")
    }
}
