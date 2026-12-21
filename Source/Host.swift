import AppKit
import WidgetKit
import os

func checkWidgets(){
    WidgetCenter.shared.getCurrentConfigurations { result in
        let log = Logger(subsystem:"io.github.rhodri-miao.PowerSankeyWidgets", category:"host")
        switch result {
        case .success(let widgets):
            let view = widgets.map { "\($0.kind) \($0.family)" }.joined(separator:",")
            log.notice("PowerSankey configurations: \(widgets.count,privacy:.public) \(view,privacy:.public)")
        case .failure(let error):
            log.error("WidgetCenter: \(String(describing:error),privacy:.public)")
        }
    }
}
import SwiftUI
import ServiceManagement

@MainActor
final class Monitor:ObservableObject {
    @Published var reading:Power?
    @Published var useBars=false
    @Published var login=SMAppService.mainApp.status == .enabled
    @Published var status=""
    private var timer:Timer?
    private var busy=false
    private var request:Task<Void,Never>?
    func start() {
        if timer == nil {
            timer=Timer.scheduledTimer(withTimeInterval:2,repeats:true){ [weak self] _ in
                Task { @MainActor in self?.sample() }
            }
            timer?.tolerance=0.25
            sample()
        }
    }
    func stop() {
        timer?.invalidate()
        timer=nil
        reading=nil
        request?.cancel()
        status=""
    }
    func sample() {
        guard !busy else {return}
        busy=true
        Task {
            let current=await Task.detached(priority:.utility){Power(PSRead())}.value
            busy=false
            if timer != nil {reading=current}
        }
    }
    func reload(){
        checkWidgets()
        WidgetCenter.shared.reloadTimelines(ofKind:"PowerSankey.Branches.Flow")
        status="已请求系统更新小组件"
        request?.cancel()
        request=Task {
            try? await Task.sleep(for:.seconds(3))
            if !Task.isCancelled {status=""}
        }
    }
    func setLogin(_ enable:Bool){
        request?.cancel()
        status=""
        do {
            let service=SMAppService.mainApp
            if enable {try service.register()}
            else {try service.unregister()}
            login=service.status == .enabled
            if service.status == .requiresApproval { status="请在系统设置的「登录项与扩展」里允许启动。" }
        } catch {
            login=SMAppService.mainApp.status == .enabled
            status="未能更改登录项，可在系统设置中管理。"
        }
    }
}

struct Details:View {
    @ObservedObject var monitor:Monitor
    var body:some View {
        VStack(alignment:.leading,spacing:15){
            Picker("图表",selection:$monitor.useBars) {
                Text("桑基图").tag(false)
                Text("功率条").tag(true)
            }.labelsHidden().pickerStyle(.segmented)
            Group {
                if let sample=monitor.reading {
                    PowerFace(data:sample,family:.systemLarge,useBars:monitor.useBars)
                } else {
                    ProgressView("正在读取功率…").controlSize(.small)
                }
            }.frame(width:370,height:312)
            Divider()
            VStack(alignment:.leading,spacing:6) {
                Link("原作 PowerSankey · @luyexuan0319",destination:URL(string:"https://github.com/luyexuan0319/PowerSankey")!)
                Text("实时读数每 2 秒更新。桌面小组件由系统定时刷新。")
                Text(monitor.status.isEmpty ? "关闭窗口后仍可按需采样，≈ 表示推算值。" : monitor.status)
            }.font(.callout).foregroundStyle(.secondary)
            HStack(spacing:10) {

                Toggle("登录时启动",isOn:Binding(get:{monitor.login},set:{monitor.setLogin($0)}))
                    .toggleStyle(.checkbox)
                Spacer()
                Button("退出"){NSApp.terminate(nil)}
                    .help("退出后，小组件可能无法获取芯片和内屏功率。")
                Button("更新小组件"){ monitor.reload() }.keyboardShortcut("r",modifiers:.command)
            }
        }.padding(20).frame(width:410)
    }
}
@main @MainActor
final class Application:NSObject, NSApplicationDelegate,NSWindowDelegate {
    private let monitor=Monitor()
    private var details:NSWindow?
    private var didOpenLink=false
    static func main() {
        let app=NSApplication.shared
        let delegate=Application()
        app.setActivationPolicy(.accessory)
        app.delegate=delegate
        withExtendedLifetime(delegate){app.run()}
    }
    func applicationDidFinishLaunching(_ notification:Notification) {
        PSListen()
        checkWidgets()
        WidgetCenter.shared.reloadTimelines(ofKind:"PowerSankey.Branches.Flow")
        let login=NSAppleEventManager.shared().currentAppleEvent?.paramDescriptor(forKeyword:AEKeyword(keyAELaunchedAsLogInItem)) != nil
        if !didOpenLink && !login && !CommandLine.arguments.contains("--background") { showDetails() }
    }
    func application(_ application:NSApplication,open urls:[URL]){
        if let url=urls.first(where:{$0.scheme=="powersankeybranches" && $0.host=="live"}){
            monitor.useBars=url.path=="/bars"
            didOpenLink=true
            showDetails()
            WidgetCenter.shared.reloadTimelines(ofKind:"PowerSankey.Branches.Flow")
        }
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool {
        showDetails()
        return true
    }
    private func showDetails(){
        if details == nil {
            let view=NSHostingView(rootView:Details(monitor:monitor))
            let window=NSWindow(contentRect:NSRect(origin:.zero,size:view.fittingSize),styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
            window.title="PowerSankey · 实时功率"
            window.contentView=view
            window.isReleasedWhenClosed=false
            window.delegate=self
            window.center()
            details=window
            let bar=NSMenu()
            let main=NSMenu()
            main.addItem(withTitle:"关闭窗口",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
            main.addItem(withTitle:"退出 PowerSankey Widgets",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
            let item=NSMenuItem()
            item.submenu=main
            bar.addItem(item)
            NSApp.mainMenu=bar
        }
        if details?.isMiniaturized == true { details?.deminiaturize(nil) }
        details?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
        monitor.start()
        checkWidgets()
    }
    func windowWillClose(_ notification:Notification){monitor.stop()}
    func windowDidMiniaturize(_ notification:Notification){monitor.stop()}
    func windowDidDeminiaturize(_ notification:Notification){monitor.start()}
}
