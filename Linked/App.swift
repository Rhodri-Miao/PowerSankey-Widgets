import AppKit
import WidgetKit
import SwiftUI
import os

// A single input-transparent plot follows a verified system window. WidgetKit
// still owns the backing material, menus, grid, URL and configuration.
@main @MainActor final class LinkedApp: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let model = DesktopModel()
    private let state = LinkStatus()
    private lazy var sampler = LiveSampler(model:model)
    private let log = Logger(subsystem:"io.github.rhodri-miao.PowerSankeyLive",category:"linked")
    private let savedKey = "LinkedWidget.v1"
    private let optionsKey = "LinkedDisplayOptions.v1"
    private let buildKey = "LinkedPlateBuild.v1"
    private var binding: PlateBinding?
    private var cached: PlateSettings?
    private var slot: PlateWindow?
    private var panel: DesktopPanel?
    private var details: NSWindow?
    private var followTimer: Timer?
    private var click: PlateLink?
    private var event: (TileSize,[Bool])?
    private var didLaunch = false
    private var openedFromWidget = false
    private var asleep = false
    private var inactive = false
    private var fetching = false
    private var pending = false
    private let startedAt = ProcessInfo.processInfo.systemUptime
    private var lastCheck = Date.distantPast
    private var lastRequest = Date.distantPast
    private var retry: Task<Void,Never>?
    private var installCheck: Task<Void,Never>?
    private static var screensAsleep: Bool {
        let displays = NSScreen.screens.compactMap { $0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber }
        return !displays.isEmpty && displays.allSatisfy { CGDisplayIsAsleep($0.uint32Value) != 0 }
    }
    private var active:Bool { !asleep && !inactive }
    private var detailsVisible: Bool { details?.isVisible == true && details?.isMiniaturized == false }
    private var build:String { Bundle.main.object(forInfoDictionaryKey:"CFBundleVersion") as? String ?? "local" }
    private var confirmed:Bool { UserDefaults.standard.string(forKey:buildKey) == build }

    static func main() {
        let app = NSApplication.shared
        let delegate = LinkedApp()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ note: Notification) {
        didLaunch = true
        state.checkLogin()
        // Starting while already asleep will not deliver a sleep notification.
        asleep = Self.screensAsleep
        if binding == nil, let data = UserDefaults.standard.data(forKey:savedKey) {
            binding = try? JSONDecoder().decode(PlateBinding.self,from:data)
        }
        if let data = UserDefaults.standard.data(forKey:optionsKey),
           let options = try? JSONDecoder().decode(PlateSettings.self,from:data) {
            cached = options
        }
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification,
                     NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.sessionDidBecomeActiveNotification,
                     NSWorkspace.didActivateApplicationNotification, NSWorkspace.activeSpaceDidChangeNotification] {
            workspace.addObserver(self,selector:#selector(environment(_:)),name:name,object:nil)
        }
        NotificationCenter.default.addObserver(self,selector:#selector(moved),name:NSApplication.didChangeScreenParametersNotification,object:nil)
        DistributedNotificationCenter.default().addObserver(self,selector:#selector(changed(_:)),
            name:NativeLink.changed,object:nil,suspensionBehavior:.deliverImmediately)
        DistributedNotificationCenter.default().addObserver(self,selector:#selector(waiting(_:)),
            name:NativeLink.waiting,object:nil,suspensionBehavior:.deliverImmediately)
        updateFocus()
        followTimer = Timer.scheduledTimer(withTimeInterval:0.45,repeats:true) { [weak self] _ in
            Task { @MainActor in self?.track() }
        }
        followTimer?.tolerance = 0.06
        log.notice("Checking native configuration. Existing binding=\(self.binding != nil,privacy:.public) displayAsleep=\(self.asleep,privacy:.public)")
        reconcile()
        // A manual first launch from Applications should have visible feedback.
        // Login items, the installer and widget deep links start quietly.
        if !openedFromWidget && !state.login && !CommandLine.arguments.contains("--background") {
            showDetails()
        }
    }

    @objc private func changed(_ notification:Notification) {
        guard let message = notification.object as? String, let data = NativeLink.parse(message) else { return }
        event = data
        installCheck?.cancel()
        installCheck = nil
        log.notice("Received native timeline hint \(message,privacy:.public)")
        scheduleCheck()
    }

    private func scheduleCheck() {
        retry?.cancel()
        retry = Task { [weak self] in
            try? await Task.sleep(for:.milliseconds(650))
            if !Task.isCancelled { self?.reconcile() }
        }
    }

    @objc private func waiting(_ notification: Notification) {
        guard let message = notification.object as? String, NativeLink.parse(message) != nil else { return }
        UserDefaults.standard.removeObject(forKey:buildKey)
        event = nil
        hide("点按小组件来连接。")
        scheduleCheck()
    }

    private func requestAfterIndexing(newSession:Bool = false) {
        guard installCheck == nil, lastRequest == Date.distantPast else { return }
        // On a clean install the first timeline may precede AppIntents indexing.
        installCheck = Task { [weak self] in
            try? await Task.sleep(for:.seconds(3))
            guard !Task.isCancelled, let self, newSession || !self.confirmed || self.cached == nil else { return }
            self.requestPlate()
        }
    }

    private func requestPlate() {
        guard Date().timeIntervalSince(lastRequest) > 30 else { return }
        lastRequest = Date()
        WidgetCenter.shared.reloadTimelines(ofKind:NativeLink.kind)
        log.notice("Requested native plate for setup or reconnection")
    }

    private func reconcile() {
        guard didLaunch && !inactive else { return }
        if fetching { pending = true; return }
        lastCheck = Date()
        fetching = true
        Task {
            defer {
                fetching = false
                if pending { pending = false; scheduleCheck() }
            }
            do {
                let list = try await WidgetCenter.shared.currentConfigurations().filter { $0.kind == NativeLink.kind }
                guard !inactive else { return }
                guard list.count == 1, let info = list.first,
                      let size = TileSize.allCases.first(where: { $0.family == info.family }) else {
                    log.notice("Matching WidgetKit configurations=\(list.count,privacy:.public)")
                    hide(list.isEmpty ? "在桌面右键选「编辑小组件」，搜索 PowerSankey Live。" : "请只保留一个「实时功率流」。")
                    click = nil
                    return
                }
                // The extension alone owns the configuration intent. Use its URL or timeline hint.
                let hinted = event?.0 == size ? event?.1 : nil
                let liveOptions = click?.flags ?? hinted
                let flags = liveOptions ?? cached?.options(for:size)
                let point = click?.point
                let clicked = click != nil
                click = nil
                let target = Target.resolve(size:size,click:point,binding:binding,
                                            allowRestore:cached?.options(for:size) != nil || liveOptions != nil)
                let identity = target?.0.identified == true
                if let (_,current) = target, let previous = binding,
                   !previous.sameProcess(pid:current.pid,start:current.launched), !clicked, hinted == nil {
                    // WidgetKit may have produced a disconnected heading before
                    // this login item launched. Request one fresh plate at most.
                    requestAfterIndexing(newSession:true)
                }
                if !confirmed && !clicked && hinted == nil { requestAfterIndexing() }
                // Never place an overlay on the previous full-data timeline.
                let ready = confirmed || clicked || hinted != nil
                log.notice("Native size=\(size.rawValue,privacy:.public) named=\(identity,privacy:.public) ready=\(ready,privacy:.public) target=\(target?.0.number ?? 0,privacy:.public)")
                guard ready, let (found,session) = target else {
                    hide("点按桌面上的「实时功率流」来连接。")
                    return
                }
                guard let flags, flags.count == 4 else {
                    requestAfterIndexing()
                    hide("点按小组件以同步编辑选项。")
                    return
                }
                if !confirmed { UserDefaults.standard.set(build,forKey:buildKey) }
                if let newOptions = PlateSettings(size:size,flags:flags), newOptions != cached {
                    cached = newOptions
                    UserDefaults.standard.set(try? JSONEncoder().encode(newOptions),forKey:optionsKey)
                }
                event = nil
                if session != binding || UserDefaults.standard.data(forKey:savedKey) == nil {
                    let restored = binding.map { !$0.sameProcess(pid:session.pid,start:session.launched) } ?? false
                    log.notice("Saved binding. New session=\(restored,privacy:.public) anchored=\(session.anchor != nil,privacy:.public)")
                    binding = session
                    UserDefaults.standard.set(try? JSONEncoder().encode(session),forKey:savedKey)
                }
                let current = Preferences(size:size,bars:flags[0],battery:flags[1],labels:flags[2],timestamp:flags[3])
                if model.settings != current { model.settings = current }
                if active { place(found) }
                else { log.notice("Paired native display. Sampling paused until screen wake.") }
            } catch {
                log.error("WidgetCenter failed: \(String(describing:error),privacy:.public)")
                if slot == nil { hide("等待系统确认桌面小组件。") }
            }
        }
    }

    private func place(_ current:PlateWindow) {
        if panel == nil {
            let view = DesktopSurface(frame:CGRect(origin:.zero,size:current.frame.size))
            let window = DesktopPanel(contentRect:current.frame,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
            window.title = "PowerSankey Live · 图表"
            window.isFloatingPanel = false
            window.isOpaque = false
            window.isReleasedWhenClosed = false
            window.isExcludedFromWindowsMenu = true
            window.hidesOnDeactivate = false
            window.ignoresMouseEvents = true
            window.backgroundColor = .clear
            window.hasShadow = false
            window.animationBehavior = .none
            window.collectionBehavior = [.canJoinAllSpaces,.stationary,.ignoresCycle,.fullScreenNone]
            window.level = NSWindow.Level(rawValue:Int(CGWindowLevelForKey(.desktopIconWindow)) + 3)
            window.contentView = view
            view.install(model:model)
            panel = window
        }
        guard let panel else { return }
        if slot?.number != current.number || slot?.frame != current.frame {
            let rect = NSStringFromRect(current.frame)
            log.notice("Following native=\(current.number,privacy:.public) rect=\(rect,privacy:.public) plot=\(panel.windowNumber,privacy:.public) passThrough=\(panel.ignoresMouseEvents,privacy:.public)")
        }
        slot = current
        if model.settings.size != current.size { model.settings.size = current.size }
        if panel.frame != current.frame { panel.setFrame(current.frame,display:true) }
        if !panel.isVisible {panel.orderFrontRegardless()}
        state.message = "已连接桌面小组件 · 每 2 秒采样"
        sampler.update(active:active)
    }

    private func hide(_ message:String) {
        if panel?.isVisible == true { panel?.orderOut(nil) }
        slot = nil
        if state.message != message { state.message = message }
        sampler.update(active:active && detailsVisible)
    }

    private func track() {
        guard active else { return }
        if let old = slot {
            guard let current = old.current(), current.visible else {
                hide("等待小组件重新出现。")
                scheduleCheck()
                return
            }
            if old.frame != current.frame { place(current); scheduleCheck() }
        }
        let elapsed = Date().timeIntervalSince(lastCheck)
        // Login items can run before either WidgetKit or the desktop is ready.
        // Recheck readiness only. These checks do not request new timelines.
        let uptime = ProcessInfo.processInfo.systemUptime - startedAt
        let retryAfter: TimeInterval = uptime < 12 ? 1 : (uptime < 45 ? 4 : 12)
        if elapsed > (slot == nil ? retryAfter : 60) { reconcile() }
    }

    @objc private func moved() { track(); scheduleCheck() }
    private func updateFocus() {
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        let muted = front != "com.apple.finder" && front != "com.apple.notificationcenterui"
        if muted != model.muted { model.muted = muted }
    }
    @objc private func environment(_ note:Notification) {
        let wasActive = active
        switch note.name {
        case NSWorkspace.screensDidSleepNotification: asleep = true
        case NSWorkspace.screensDidWakeNotification: asleep = false
        case NSWorkspace.sessionDidResignActiveNotification: inactive = true
        case NSWorkspace.sessionDidBecomeActiveNotification: inactive = false
        case NSWorkspace.activeSpaceDidChangeNotification: moved()
        default: updateFocus()
        }
        if !wasActive && active { updateFocus() }
        if wasActive != active {
            if active { reconcile(); sampler.update(active:detailsVisible) }
            else { hide("屏幕休眠时暂停采样。") }
        }
    }

    private func bindingFromTap(_ point:CGPoint) {
        guard let tapped = PlateWindow.at(point),
              let (_,session) = Target.resolve(size:tapped.size,click:point,binding:nil) else { return }
        binding = session
        UserDefaults.standard.set(try? JSONEncoder().encode(session),forKey:savedKey)
    }
    func application(_ application:NSApplication,open urls:[URL]) {
        guard let url = urls.first, let link = PlateLink(url:url,point:NSEvent.mouseLocation) else { return }
        openedFromWidget = true
        if url.query == "connect=1" {
            UserDefaults.standard.removeObject(forKey:buildKey)
            event = nil
            bindingFromTap(link.point)
            if didLaunch { requestPlate() }
            return
        }
        let connected = slot != nil
        click = link
        reconcile()
        if connected { showDetails() }
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool) -> Bool {
        showDetails()
        return false
    }
    private func showDetails() {
        state.checkLogin()
        if details == nil {
            let view = NSHostingView(rootView:LinkedDetails(model:model,state:state,reconnect:{ [weak self] in
                self?.requestPlate()
                self?.reconcile()
            }))
            let window = NSWindow(contentRect:NSRect(origin:.zero,size:view.fittingSize),styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
            window.title = "PowerSankey · 实时功率"
            window.contentView = view
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            details = window
        }
        if details?.isMiniaturized == true { details?.deminiaturize(nil) }
        details?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
        sampler.update(active:active)
        reconcile()
    }
    func windowWillClose(_ notification:Notification) { sampler.update(active:active && slot != nil) }
    func windowDidMiniaturize(_ notification:Notification) { sampler.update(active:active && slot != nil) }
    func windowDidDeminiaturize(_ notification:Notification) { sampler.update(active:active) }
}
