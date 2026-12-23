import AppKit
import SwiftUI
import WidgetKit

struct Preferences: Equatable {
    var size: TileSize = .medium
    var bars = false
    var battery = true
    var labels = true
    var timestamp = true
    let interval = 2
}

@MainActor final class DesktopModel: ObservableObject {
    @Published var sample: Power?
    @Published var settings = Preferences()
    @Published var stale = false
    @Published var muted = false
}

struct DesktopFace: View {
    @ObservedObject var model: DesktopModel
    @Environment(\.colorSchemeContrast) private var contrast
    var body: some View {
        let p = model.settings
        Group {
            if let value = model.sample {
                PowerFace(data:value, family:p.size.family, showBattery:p.battery,
                          showLabels:p.labels, showTime:p.timestamp, useBars:p.bars,
                          stale:model.stale, showSeconds:true)
            } else {
                ProgressView("正在读取功率…").controlSize(.small)
            }
        }
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .padding(.horizontal,p.size == .small ? 16 : 18)
        .padding(.vertical,p.size == .small ? 16 : 18)
        .opacity(model.muted && contrast != .increased ? 0.65 : 1)
        .transaction { $0.animation = nil }
    }
}

final class DesktopPanel: NSPanel {
    override var canBecomeMain: Bool { false }
    override var canBecomeKey: Bool { false }
}

@MainActor final class DesktopSurface: NSView {
    func install(model: DesktopModel) {
        let content = NSHostingView(rootView: DesktopFace(model:model))
        content.sizingOptions = []
        content.frame = bounds
        content.autoresizingMask = [.width, .height]
        subviews = [content]
    }
}
