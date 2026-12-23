import Foundation
import WidgetKit
import AppIntents
import os

struct Reading: TimelineEntry {
    let date: Date
    let data: Power
    let choices: FlowSettings
    var stale = false
}

private func requestPower(timeline: Bool) async -> Power {
    let start = ProcessInfo.processInfo.systemUptime
    let value: Power = await withCheckedContinuation { continuation in
        DispatchQueue.global(qos: .utility).async {
            continuation.resume(returning: Power(PSRequest(timeline)))
        }
    }
    let ms = Int((ProcessInfo.processInfo.systemUptime - start) * 1000)
    let age = value.stamp.map { Int(Date().timeIntervalSince($0) * 1000) } ?? -1
    Logger(subsystem:"io.github.rhodri-miao.PowerSankeyWidgets", category:"widget")
        .notice("Snapshot timeline=\(timeline,privacy:.public) durationMs=\(ms,privacy:.public) ageMs=\(age,privacy:.public) system=\(value.system != nil,privacy:.public) chip=\(value.chip != nil,privacy:.public)")
    return value
}

struct PowerSource: AppIntentTimelineProvider {
    typealias Intent = FlowSettings
    func placeholder(in context: Context) -> Reading {
        Reading(date: Date(),data:.sample,choices:FlowSettings())
    }
    func snapshot(for configuration: FlowSettings, in context: Context) async -> Reading {
        if context.isPreview { return Reading(date:Date(), data:.sample,choices:configuration) }
        let value = await requestPower(timeline: false)
        return Reading(date: Date(), data: value, choices: configuration)
    }
    func timeline(for configuration:FlowSettings,in context:Context) async -> Timeline<Reading> {
        await timeline(for: configuration)
    }

    // Identical path for WidgetKit and the optional local sensor smoke test.
    func timeline(for configuration: FlowSettings) async -> Timeline<Reading> {
        let value = await requestPower(timeline: true)
        let now = Date()
        let schedule = SnapshotSchedule(value, now: now)
        var entries = [Reading(date:now, data:value, choices:configuration, stale:schedule.alreadyStale)]
        if let date = schedule.markStale {
            entries.append(Reading(date:date, data:value, choices:configuration, stale:true))
        }
        return Timeline(entries:entries, policy:.after(schedule.reloadAfter))
    }
}
