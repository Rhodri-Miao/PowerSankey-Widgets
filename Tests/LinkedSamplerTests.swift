import Foundation

// Exercise the actual linked sampler without launching a widget or changing login items.
@main @MainActor
struct LinkedSamplerTests {
    static func main() async throws {
        let model = DesktopModel()
        let sampler = LiveSampler(model:model)
        precondition(model.settings.interval == 2)
        func next(after previous:Date) async throws -> Date {
            for _ in 0..<120 {
                if let sample = model.sample, sample.system != nil, let stamp = sample.stamp,
                   stamp > previous && !model.stale { return stamp }
                try await Task.sleep(for:.milliseconds(100))
            }
            fatalError("A fresh power sample was unavailable. Check hardware and system load.")
        }
        sampler.update(active:true)
        defer { sampler.update(active:false) }
        var previous = try await next(after:.distantPast)
        var intervals: [Int] = []
        for _ in 0..<3 {
            let current = try await next(after:previous)
            intervals.append(Int(current.timeIntervalSince(previous) * 1000))
            previous = current
        }
        sampler.update(active:false)
        try await Task.sleep(for:.milliseconds(2300))
        precondition(model.stale && model.sample?.stamp == previous)
        sampler.update(active:true)
        _ = try await next(after:previous)
        print("PASS linked sampler, pause and resume. Observed intervals in ms \(intervals) including warm-up.")
    }
}
