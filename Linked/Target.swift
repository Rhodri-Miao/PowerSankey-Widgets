import AppKit
import WidgetKit

// The system can omit titles. Keep the verified position on its own display,
// in addition to the window identity that is valid for a single session.
struct PlateAnchor: Codable, Equatable {
    let frame: CGRect
    let screen: CGRect
    init?(frame: CGRect, screens: [CGRect]) {
        let matches = screens.filter { $0.contains(frame) }
        guard matches.count == 1 else { return nil }
        self.frame = frame
        self.screen = matches[0]
    }
}

struct PlateBinding: Codable, Equatable {
    let id: CGWindowID
    let pid: pid_t
    let launched: TimeInterval
    var anchor: PlateAnchor? = nil
    func sameProcess(pid: pid_t, start: TimeInterval) -> Bool {
        self.pid == pid && launched == start
    }
    func matches(_ slot: PlateWindow, _ processStart:TimeInterval) -> Bool {
        sameProcess(pid:slot.owner,start:processStart) && id == slot.number
    }
}

enum Target {
    // launchd can start NotificationCenter without an NSWorkspace launchDate.
    // Check the process start time, not just a PID which macOS might reuse.
    static func processStart(_ process:NSRunningApplication) -> TimeInterval? {
        if let date = process.launchDate { return date.timeIntervalSince1970 }
        var info = kinfo_proc()
        var length = MemoryLayout<kinfo_proc>.size
        var key: [Int32] = [CTL_KERN,KERN_PROC,KERN_PROC_PID,process.processIdentifier]
        guard sysctl(&key,4,&info,&length,nil,0) == 0, length == MemoryLayout<kinfo_proc>.size else { return nil }
        let stamp = info.kp_proc.p_starttime
        guard stamp.tv_sec > 0 else { return nil }
        return Double(stamp.tv_sec) + Double(stamp.tv_usec) / 1_000_000
    }

    static func choose(_ windows: [PlateWindow], size:TileSize, click:CGPoint?,
                       binding:PlateBinding?, start:TimeInterval, screens:[CGRect] = [], allowRestore:Bool = false) -> PlateWindow? {
        let candidates = windows.filter { $0.visible && $0.size == size }
        let named = candidates.filter(\.identified)
        if named.count == 1 { return named.first }
        if let click {
            let hits = candidates.filter { $0.frame.contains(click) && (named.isEmpty || $0.identified) }
            return hits.count == 1 ? hits[0] : nil
        }
        guard let binding else { return nil }
        if let exact = candidates.first(where:{ binding.matches($0,start) && (named.isEmpty || $0.identified) }) {
            return exact
        }
        // Only after a new Notification Center session and a single configured
        // instance. Never pick the first same-size tile, or a nearby position.
        guard allowRestore, named.isEmpty, let anchor = binding.anchor else { return nil }
        let matches = candidates.filter {
            !binding.sameProcess(pid:$0.owner,start:start) &&
            PlateAnchor(frame:$0.frame,screens:screens) == anchor
        }
        return matches.count == 1 ? matches[0] : nil
    }

    @MainActor static func resolve(size:TileSize, click:CGPoint?, binding:PlateBinding?, allowRestore:Bool = false) -> (PlateWindow,PlateBinding)? {
        guard let height = NSScreen.screens.first?.frame.maxY,
              let owner = NSRunningApplication.runningApplications(withBundleIdentifier:"com.apple.notificationcenterui").first,
              let start = processStart(owner),
              let all = CGWindowListCopyWindowInfo(.optionOnScreenOnly,kCGNullWindowID) as? [[String:Any]]
        else { return nil }
        let candidates = all.compactMap { PlateWindow(info:$0, desktopHeight:height, ownerPID:owner.processIdentifier) }
        let screens = NSScreen.screens.map(\.frame)
        guard let slot = choose(candidates,size:size,click:click,binding:binding,start:start,
                                screens:screens,allowRestore:allowRestore) else { return nil }
        return (slot,PlateBinding(id:slot.number,pid:slot.owner,launched:start,
                                  anchor:PlateAnchor(frame:slot.frame,screens:screens)))
    }
}
