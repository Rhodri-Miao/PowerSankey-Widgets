import SwiftUI
import WidgetKit
import AppIntents

struct WidgetFace: View {
    @Environment(\.widgetFamily) var family
    let entry:Reading
    var body:some View {
        PowerFace(data:entry.data, family:family, showBattery:entry.choices.battery, showLabels:entry.choices.labels, showTime:entry.choices.timestamp, useBars:entry.choices.bars, stale:entry.stale, refreshLink:refreshURL)
            // A transparent base loses edge alpha in desktop monochrome rendering.
            // Give WidgetKit a system base to sample and let it remove the background.
            .containerBackground(for:.widget) { Color(nsColor:.windowBackgroundColor) }
            .widgetURL(URL(string:entry.choices.bars ? "powersankeybranches://live/bars" : "powersankeybranches://live/flow"))
    }
}
@main
struct FlowWidget: Widget {
    var body:some WidgetConfiguration {
        AppIntentConfiguration(kind:flowKind,intent:FlowSettings.self,provider:PowerSource()) { entry in
            WidgetFace(entry:entry)
        }
        .configurationDisplayName("功率流")
        .description("点按时间请求更新，点按图表查看实时数据。")
        .supportedFamilies([.systemSmall,.systemMedium,.systemLarge])
        .containerBackgroundRemovable(true)
    }
}
