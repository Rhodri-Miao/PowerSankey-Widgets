import SwiftUI
import WidgetKit

// The host supplies the container, margins, corner treatment and rendering mode.
struct PowerFace: View {
    let data:Power
    let family:WidgetFamily
    var showBattery=true, showLabels=true, showTime=true, useBars=false
    var stale = false
    var refreshLink: URL?
    var showSeconds = false
    private var small:Bool {family == .systemSmall}
    private var large:Bool {family == .systemLarge}
    private var hasCharge:Bool {showBattery && data.percent != nil}
    private var time:String {
        guard let stamp = data.stamp else { return "—" }
        let f=DateFormatter()
        f.dateFormat = showSeconds ? "HH:mm:ss" : "HH:mm"
        return f.string(from:stamp)
    }
    private var warning: some View {
        Image(systemName:"clock.badge.exclamationmark")
            .font(.caption).accessibilityLabel("读数已旧")
    }
    private var timeLabel: some View {
        HStack(spacing: 3) {
            if stale { warning }
            Text(verbatim:time).monospacedDigit()
        }
        .foregroundStyle(showSeconds ? AnyShapeStyle(.primary.opacity(0.68)) : AnyShapeStyle(.secondary))
        .contentShape(Rectangle())
        .accessibilityElement(children:.ignore)
        .accessibilityLabel(stale ? "读数已旧，采样时间 \(time)" : "采样时间 \(time)")
    }
    private var status:some View {
        HStack(spacing:small ? 5 : 12){
            if hasCharge,let percent=data.percent {
                HStack(spacing:4){
                    Image(systemName:data.batteryIcon).accessibilityHidden(true)
                    Text(verbatim:"\(Int(percent.rounded()))%").monospacedDigit()
                }.accessibilityElement(children:.combine)
            }
            if small {Spacer(minLength:0)}
            if showTime {
                if let refreshLink {
                    Link(destination: refreshLink) { timeLabel }
                        .buttonStyle(.plain)
                        .accessibilityHint("请求更新小组件")
                } else {
                    timeLabel
                }
            }
        }.font(large ? .body : small ? .subheadline : .callout)
    }
    private var reading:some View {
        HStack(alignment:.firstTextBaseline,spacing:3){
            Text(verbatim:data.totalLabel).font(large ? .largeTitle : small ? .title2 : .title).monospacedDigit()
            Text(verbatim:"W").font(large ? .title2 : .body).foregroundStyle(showSeconds ? AnyShapeStyle(.primary.opacity(0.68)) : AnyShapeStyle(.secondary))
            if stale && !showTime { warning }
        }
        .accessibilityElement(children:.ignore).accessibilityLabel(stale && !showTime ? "读数已旧，整机功率 \(data.totalLabel) 瓦" : "整机功率 \(data.totalLabel) 瓦")
    }
    private var headlineIcon:String {
        if useBars {
            if data.inputs.count>1 && small {return "bolt.batteryblock"}
            if data.inputs.count==1 && (small || !data.charging || !showLabels) {
                return data.inputs[0].id=="battery" ? data.batteryIcon : data.inputs[0].symbol
            }
        }
        return "laptopcomputer"
    }
    private var headline:some View {
        HStack(spacing:6) {
            if large {
                Image(systemName:headlineIcon).font(.title3)
                Text("整机功率").font(.headline)
            } else {
                ViewThatFits(in:.horizontal) {
                    if !small {
                        HStack(spacing:6) {
                            Image(systemName:headlineIcon).font(.title3)
                            Text("整机功率").font(.headline)
                            reading
                        }.fixedSize()
                    }
                    HStack(spacing:6) {
                        Image(systemName:headlineIcon).font(.title3)
                        reading
                    }.fixedSize()
                    reading.fixedSize()
                }
            }
            Spacer(minLength:0)
            if !small { status.fixedSize() }
        }
    }
    @ViewBuilder private var lower:some View {
        if large && showLabels && !data.breakdown.isEmpty {
            VStack(alignment:.leading,spacing:9){
                Divider()
                HStack(spacing:0) {
                    ForEach(data.breakdown) { item in
                        VStack(alignment:.leading,spacing:4) {
                            Text(verbatim:item.name).font(.callout).foregroundStyle(.secondary)
                            Text(verbatim:item.label()+" W").monospacedDigit().font(.headline)
                        }.frame(maxWidth:.infinity,alignment:.leading)
                    }
                }
            }
        } else if small && (hasCharge || showTime) {
            status
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:large ? 12 : 5){
            headline
            if large {
                HStack(alignment:.firstTextBaseline){
                    reading
                    Spacer(minLength:4)
                    Text(verbatim:data.mode).font(.body).foregroundStyle(.secondary)
                }
            }
            if data.system == nil {
                VStack(spacing:6){
                    Image(systemName:"bolt.horizontal.circle").font(.title2)
                    Text(data.switching ? "供电切换中" : "等待读数").font(.headline)
                    Text("点按查看实时功率").font(.subheadline).foregroundStyle(.secondary)
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                FlowDiagram(data:data,small:small,large:large,showLabels:showLabels,useBars:useBars)
                if data.chip == nil {
                    Text(small ? "点按获取分项" : "点按打开 PowerSankey Widgets，获取分项功率")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            lower
        }.lineLimit(1).symbolRenderingMode(.monochrome)
    }
}
