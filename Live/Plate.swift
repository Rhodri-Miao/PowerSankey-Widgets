import AppKit
import WidgetKit

// Validate the configuration link before matching a system-owned tile.
struct PlateLink {
    let point: CGPoint
    let flags: [Bool]

    init?(url: URL, point: CGPoint) {
        let value = String(url.path.dropFirst())
        guard url.scheme == "powersankeylive", url.host == "desktop", value.count == 4,
              value.allSatisfy({ $0 == "0" || $0 == "1" }) else { return nil }
        self.point = point
        flags = value.map { $0 == "1" }
    }
}

struct PlateWindow {
    let number: CGWindowID
    let owner: pid_t
    let frame: CGRect
    let size: TileSize
    let visible: Bool
    let identified: Bool
    let isLiveTitle: Bool

    init?(info: [String:Any], desktopHeight: CGFloat, ownerPID: pid_t) {
        guard let number = info[kCGWindowNumber as String] as? CGWindowID,
              let pid = info[kCGWindowOwnerPID as String] as? pid_t, pid == ownerPID,
              info[kCGWindowLayer as String] as? Int32 == CGWindowLevelForKey(.desktopIconWindow) + 2,
              let dict = info[kCGWindowBounds as String] as? [String:Any],
              var bounds = CGRect(dictionaryRepresentation:dict as CFDictionary) else { return nil }
        // macOS can omit titles. If present, reject other desktop widgets.
        let title = info[kCGWindowName as String] as? String ?? ""
        let liveTitle = title == "实时功率流"
        let legacy = title == "功率流" || title.contains("::" + NativeLink.kind)
        if !title.isEmpty && !liveTitle && !legacy { return nil }
        self.isLiveTitle = liveTitle
        bounds.origin.y = desktopHeight - bounds.maxY
        let rect = bounds.insetBy(dx:8, dy:8)
        guard let size = TileSize.allCases.first(where: {
            abs($0.dimensions.width - rect.width) <= 2 && abs($0.dimensions.height - rect.height) <= 2
        }) else { return nil }
        self.identified = !title.isEmpty
        self.number = number
        self.owner = ownerPID
        self.size = size
        self.frame = rect
        self.visible = (info[kCGWindowIsOnscreen as String] as? Bool ?? false)
            && (info[kCGWindowAlpha as String] as? Double ?? 1) > 0
    }

    @MainActor static func at(_ point: CGPoint) -> PlateWindow? {
        guard let height = NSScreen.screens.first?.frame.maxY,
              let process = NSRunningApplication.runningApplications(withBundleIdentifier:"com.apple.notificationcenterui").first,
              let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly,kCGNullWindowID) as? [[String:Any]]
        else { return nil }
        for info in windows {
            if let slot = PlateWindow(info:info, desktopHeight:height, ownerPID:process.processIdentifier),
               slot.visible, slot.frame.contains(point) { return slot }
        }
        return nil
    }

    @MainActor func current() -> PlateWindow? {
        guard let height = NSScreen.screens.first?.frame.maxY,
              let info = (CGWindowListCopyWindowInfo(.optionIncludingWindow,number) as? [[String:Any]])?.first,
              let slot = PlateWindow(info:info, desktopHeight:height, ownerPID:owner),
              slot.number == number else { return nil }
        return slot
    }
}
