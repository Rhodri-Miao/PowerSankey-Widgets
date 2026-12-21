import AppIntents
import WidgetKit

struct FlowSettings: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "功率流"
    static var description = IntentDescription("选择图表样式和显示的读数。")
    @Parameter(title: "使用功率条", default: false) var bars: Bool
    @Parameter(title: "显示电池电量", default: true) var battery: Bool
    @Parameter(title: "显示支路功率", default: true) var labels: Bool
    @Parameter(title: "显示采样时间", default: true) var timestamp: Bool
}
