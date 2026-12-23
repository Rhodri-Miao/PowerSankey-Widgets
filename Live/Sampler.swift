import Foundation
import os

@MainActor final class LiveSampler {
    private let model: DesktopModel
    private let log = Logger(subsystem:"io.github.rhodri-miao.PowerSankeyLive",category:"desktop")
    private var interval = 0
    private var options: Preferences { model.settings }
    init(model: DesktopModel) { self.model = model }
    private var ticker: DispatchSourceTimer?
    private let reader = DispatchQueue(label:"io.github.rhodri-miao.PowerSankeyLive.read", qos:.utility)
    private var reading = false
    private var generation = 0
    private var resetNext = true
    private let diagnostics = CommandLine.arguments.contains("--diagnostics")

    func update(active: Bool, reset: Bool = false) {
        if active == (ticker != nil) && options.interval == interval && !reset { return }
        if reset || !active { resetNext = true; model.stale = true }
        interval = options.interval
        ticker?.cancel()
        generation += 1
        guard active else { ticker = nil; return }
        let source = DispatchSource.makeTimerSource(queue:.main)
        source.schedule(deadline:.now(), repeating:.seconds(options.interval), leeway:.milliseconds(80))
        source.setEventHandler { [weak self] in self?.tick() }
        ticker = source
        source.resume()
    }

    private func tick() {
        guard ticker != nil else { return }
        if let measured = model.sample?.stamp, Date().timeIntervalSince(measured) > Double(options.interval) * 2.5 {
            model.stale = true
        }
        guard !reading else { return }
        reading = true
        let token = generation, reset = resetNext
        resetNext = false
        reader.async { [weak self] in
            let start = ProcessInfo.processInfo.systemUptime
            let value = autoreleasepool { () -> Power in
                if reset { PSReset() }
                return Power(PSRead())
            }
            let ms = Int((ProcessInfo.processInfo.systemUptime - start) * 1000)
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.reading = false
                guard token == self.generation else {
                    if self.ticker != nil { self.tick() }
                    return
                }
                self.model.stale = value.stamp.map { abs($0.timeIntervalSinceNow) > Double(self.interval) * 2.5 } ?? true
                self.model.sample = value
                if self.diagnostics {
                    let watts = value.totalLabel, stamp = value.stamp?.timeIntervalSince1970 ?? 0
                    self.log.notice("Desktop sample=\(stamp,privacy:.public) watts=\(watts,privacy:.public) readMs=\(ms,privacy:.public)")
                }
            }
        }
    }
}
