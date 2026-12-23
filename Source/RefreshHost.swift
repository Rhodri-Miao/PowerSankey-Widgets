import AppKit
import WidgetKit
import os

// A probe is a local measurement, never a scheduled WidgetCenter reload.
// WidgetKit, not the host, decides whether and when a request is displayed.
@MainActor
final class RefreshHost: NSObject {
    private let log = Logger(subsystem:"io.github.rhodri-miao.PowerSankeyWidgets", category:"refresh")
    private static let historyKey = "automaticReloadDates"
    private var policy = RefreshPolicy(requests: UserDefaults.standard.array(forKey: historyKey) as? [Date] ?? [])
    private var installed = false
    private var screenAwake = true
    private var activeSession = true
    private var checking = false
    private var probing = false
    private var resampling = false
    private var lastCheck = Date.distantPast
    private var lastRequest = Date.distantPast
    private var timer: Timer?
    var showingDetails = false
    var active: Bool { screenAwake && activeSession }

    func start() {
        PSListen { [weak self] numbers in
            // Bridge delivers only timeline replies here, on the main queue.
            self?.served(Power(numbers))
        }
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification,
                     NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            center.addObserver(self, selector: #selector(environmentChanged(_:)), name: name, object: nil)
        }
        checkWidgets()
    }

    @objc private func environmentChanged(_ note: Notification) {
        let wasActive = active
        switch note.name {
        case NSWorkspace.screensDidSleepNotification: screenAwake = false
        case NSWorkspace.screensDidWakeNotification: screenAwake = true
        case NSWorkspace.sessionDidResignActiveNotification: activeSession = false
        case NSWorkspace.sessionDidBecomeActiveNotification: activeSession = true
        default: return
        }
        guard active != wasActive else { return }
        if !active {
            timer?.invalidate()
            timer = nil
            policy.pause()
            return
        }
        checkWidgets(waking: true)
    }

    private func served(_ value: Power) {
        policy.served(value)
        log.notice("Replied to timeline request")
        if !installed {
            // During an add, the first timeline can precede registration.
            // Allow WidgetCenter to settle without an always-on idle timer.
            timer?.invalidate()
            timer = Timer.scheduledTimer(withTimeInterval: 8, repeats: false) { [weak self] _ in
                Task { @MainActor in self?.checkWidgets() }
            }
        }
    }

    func checkWidgets(waking: Bool = false, probeAfter: Bool = false) {
        guard active, !checking else { return }
        checking = true
        Task {
            defer { checking = false }
            do {
                let widgets = try await WidgetCenter.shared.currentConfigurations()
                installed = widgets.contains { $0.kind == flowKind }
                lastCheck = Date()
                log.notice("Widget configured=\(self.installed, privacy:.public)")
                if !installed { policy = RefreshPolicy(requests: policy.requests) }
                schedule()
                if waking || probeAfter { probe(waking: waking) }
            } catch {
                log.error("Widget configurations unavailable: \(error.localizedDescription)")
                schedule()
            }
        }
    }

    private func schedule() {
        timer?.invalidate()
        timer = nil
        guard active, installed else { return }
        let interval: TimeInterval = ProcessInfo.processInfo.isLowPowerModeEnabled ? 90 : 45
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: false) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if Date().timeIntervalSince(self.lastCheck) >= 300 {
                    self.checkWidgets(probeAfter: true)
                } else {
                    self.probe()
                    self.schedule()
                }
            }
        }
        timer?.tolerance = interval * 0.2
    }

    private func probe(waking: Bool = false) {
        let now = Date()
        guard active, installed, !probing, waking || !showingDetails,
              now.timeIntervalSince(lastRequest) >= 120, policy.available(at: now) else { return }
        probing = true
        Task {
            let value = await Power.measure(reset: waking)
            probing = false
            observe(value, waking: waking)
        }
    }

    func observe(_ value: Power, waking: Bool = false) {
        let now = Date()
        guard installed, active, now.timeIntervalSince(lastRequest) >= 120,
              let reason = policy.observe(value, at: now, waking: waking) else { return }
        UserDefaults.standard.set(policy.requests, forKey: Self.historyKey)
        request(reason.rawValue)
    }

    // A timestamp link can launch the accessory app when it isn't running.
    // Warm its cache before asking WidgetKit, without opening the live window.
    func resample() {
        guard !resampling, Date().timeIntervalSince(lastRequest) >= 5 else { return }
        resampling = true
        Task {
            _ = await Power.measure()
            resampling = false
            request("timestamp")
        }
    }

    @discardableResult
    func request(_ reason: String) -> Bool {
        let now = Date()
        guard now.timeIntervalSince(lastRequest) >= 5 else { return false }
        lastRequest = now
        log.notice("Requesting reload reason=\(reason,privacy:.public)")
        WidgetCenter.shared.reloadTimelines(ofKind: flowKind)
        return true
    }
}

extension Power {
    // The cold IOReport window can block for 720 ms. Keep it off the main
    // actor and out of the Swift concurrency cooperative executor.
    static func measure(reset: Bool = false) async -> Power {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                if reset { PSReset() }
                continuation.resume(returning: Power(PSRead()))
            }
        }
    }
}
