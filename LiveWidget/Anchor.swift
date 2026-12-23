import AppKit
import WidgetKit
import SwiftUI
import AppIntents
import os

private let plateKind = NativeLink.kind

// WidgetKit owns the material, hit testing and the configuration. Measurements
// never enter this timeline. The live companion supplies the transparent plot.
struct PlateEntry: TimelineEntry {
    let date = Date()
    let options: FlowSettings
    var preview = false
    var connected = false
}
struct PlateProvider: AppIntentTimelineProvider {
    typealias Intent = FlowSettings
    func placeholder(in context: Context) -> PlateEntry {
        PlateEntry(options:FlowSettings(), preview:true)
    }
    func snapshot(for configuration: FlowSettings, in context: Context) async -> PlateEntry {
        PlateEntry(options:configuration, preview:context.isPreview)
    }
    func timeline(for configuration: FlowSettings, in context: Context) async -> Timeline<PlateEntry> {
        // Use the owning app only. Other running widgets with similar names
        // must never make a disconnected plate look active.
        let bundleID = String((Bundle.main.bundleIdentifier ?? "").dropLast(".Flow".count))
        let connected = NSRunningApplication.runningApplications(withBundleIdentifier:bundleID)
            .contains { $0.executableURL?.lastPathComponent == "PowerSankeyLive" && !$0.isTerminated }
        let message = NativeLink.key(context.family,configuration)
        // A configuration change is a hint. The host validates the system's
        // WidgetInfo before it chooses a target or attaches a view.
        DistributedNotificationCenter.default().postNotificationName(
            connected ? NativeLink.changed : NativeLink.waiting, object:message, userInfo:nil, deliverImmediately:true)
        Logger(subsystem:"io.github.rhodri-miao.PowerSankeyLive",category:"plate")
            .notice("Native plate ready \(message,privacy:.public) connected=\(connected,privacy:.public)")
        return Timeline(entries:[PlateEntry(options:configuration,connected:connected)], policy:.never)
    }
}
struct PlateView: View {
    @Environment(\.widgetFamily) var family
    let entry: PlateEntry
    var body: some View {
        let settings = entry.options
        let small = family == .systemSmall
        let flags = [settings.bars, settings.battery, settings.labels, settings.timestamp]
            .map { $0 ? "1" : "0" }.joined()
        Group {
            if entry.preview {
                PowerFace(data:.sample, family:family, showBattery:settings.battery,
                          showLabels:settings.labels, showTime:settings.timestamp,
                          useBars:settings.bars, showSeconds:true)
            } else if entry.connected {
                // The status, title, measurements and chart share a single
                // baseline and color in the companion. Keep the native hit area.
                Color.clear.contentShape(Rectangle())
                    .accessibilityElement(children:.ignore)
                    .accessibilityLabel("实时功率流，点按查看详情")
            } else {
                HStack(spacing:6) {
                    Image(systemName:"laptopcomputer").font(.title3)
                    if !small { Text("整机功率").font(.headline).lineLimit(1) }
                }
                .frame(width:small ? 22 : 80, height:family == .systemLarge ? 20 : 26, alignment:.leading)
                .accessibilityElement(children:.ignore)
                .accessibilityLabel("实时功率，点按连接 PowerSankey Live")
            }
        }
        .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        .padding(small ? 16 : 18)
        .containerBackground(for:.widget) { Color(nsColor:.windowBackgroundColor) }
        .widgetURL(URL(string:"powersankeylive://desktop/\(flags)" + (entry.connected ? "" : "?connect=1")))
    }
}
@main struct PowerSankeyPlate: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind:plateKind, intent:FlowSettings.self,
                               provider:PlateProvider()) { entry in PlateView(entry:entry) }
            .configurationDisplayName("实时功率流")
            .description("PowerSankey Live 运行时每两秒采样。点按连接或查看详情，右键编辑图表。")
            .supportedFamilies([.systemSmall,.systemMedium,.systemLarge])
            .contentMarginsDisabled()
            .containerBackgroundRemovable(true)
    }
}
