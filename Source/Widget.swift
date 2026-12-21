import SwiftUI
import WidgetKit
import AppIntents
import os

struct Reading: TimelineEntry {
    let date: Date
    let data: Power
    let choices: FlowSettings
}
struct PowerSource: AppIntentTimelineProvider {
    typealias Intent = FlowSettings
    func placeholder(in context: Context) -> Reading {
        Reading(date: Date(),data:.sample,choices:FlowSettings())
    }
    func snapshot(for configuration: FlowSettings, in context: Context) async -> Reading {
        if context.isPreview { return Reading(date:Date(), data:.sample,choices:configuration) }
        return await read(configuration)
    }
    func read(_ config:FlowSettings) async -> Reading {
        let value = await Task.detached(priority:.utility){ Power(PSRequest()) }.value
        Logger(subsystem:"io.github.rhodri-miao.PowerSankeyWidgets", category:"widget").notice("Snapshot system=\(value.system != nil,privacy:.public) chip=\(value.chip != nil,privacy:.public) display=\(value.display != nil,privacy:.public) bars=\(config.bars,privacy:.public) batteryOption=\(config.battery,privacy:.public) labels=\(config.labels,privacy:.public) time=\(config.timestamp,privacy:.public)")
        return Reading(date:Date(),data:value,choices:config)
    }
    func timeline(for configuration:FlowSettings,in context:Context) async -> Timeline<Reading> {
        let entry=await read(configuration)
        return Timeline(entries:[entry],policy:.after(Date().addingTimeInterval(900)))
    }
}
struct WidgetFace: View {
    @Environment(\.widgetFamily) var family
    let entry:Reading
    var body:some View {
        PowerFace(data:entry.data, family:family, showBattery:entry.choices.battery, showLabels:entry.choices.labels, showTime:entry.choices.timestamp, useBars:entry.choices.bars)
            // A transparent base loses edge alpha in desktop monochrome rendering.
            // Give WidgetKit a system base to sample and let it remove the background.
            .containerBackground(for:.widget) { Color(nsColor:.windowBackgroundColor) }
            .widgetURL(URL(string:entry.choices.bars ? "powersankeybranches://live/bars" : "powersankeybranches://live/flow"))
    }
}
@main
struct FlowWidget: Widget {
    var body:some WidgetConfiguration {
        AppIntentConfiguration(kind:"PowerSankey.Branches.Flow",intent:FlowSettings.self,provider:PowerSource()) { entry in
            WidgetFace(entry:entry)
        }
        .configurationDisplayName("功率流")
        .description("查看供电来源与分项功率。点按查看实时数据。")
        .supportedFamilies([.systemSmall,.systemMedium,.systemLarge])
        .containerBackgroundRemovable(true)
    }
}
