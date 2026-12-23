import SwiftUI
import ServiceManagement
import os

@MainActor final class LinkStatus: ObservableObject {
    @Published var message = "正在确认桌面上的功率流…"
    @Published var login = SMAppService.mainApp.status == .enabled
    private let log = Logger(subsystem:"io.github.rhodri-miao.PowerSankeyLive",category:"login")

    func checkLogin() {
        let service = SMAppService.mainApp
        let status = service.status
        login = status == .enabled
        log.notice("Login item enabled=\(self.login,privacy:.public) status=\(status.rawValue,privacy:.public)")
    }

    func loginChanged(_ enabled:Bool) {
        let service = SMAppService.mainApp
        do {
            if enabled {
                if service.status != .requiresApproval && service.status != .enabled { try service.register() }
            } else {
                try service.unregister()
            }
            if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        } catch { NSAlert(error:error).runModal() }
        login = service.status == .enabled
    }
}

struct LinkedDetails: View {
    @ObservedObject var model: DesktopModel
    @ObservedObject var state: LinkStatus
    let reconnect: () -> Void
    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            let options = model.settings
            Group {
                if let data = model.sample {
                    PowerFace(data:data,family:.systemLarge,showBattery:options.battery,showLabels:options.labels,
                              showTime:true,useBars:options.bars,stale:model.stale,showSeconds:true)
                } else { ProgressView("正在读取功率…") }
            }.frame(width:370,height:310)
            Divider()
            Text(state.message).font(.callout)
            Text("右键点按桌面小组件可编辑图表。关闭详情后继续采样。")
                .font(.callout).foregroundStyle(.secondary)
            Link("原作 PowerSankey · @luyexuan0319",destination:URL(string:"https://github.com/luyexuan0319/PowerSankey")!)
                .font(.callout)
            HStack {
                Toggle("登录时启动",isOn:Binding(get:{state.login},set:{state.loginChanged($0)}))
                Spacer()
                Button("退出"){ NSApp.terminate(nil) }
                Button("重新连接",action:reconnect)
            }
        }.padding(20).frame(width:410)
        .onReceive(NotificationCenter.default.publisher(for:NSApplication.didBecomeActiveNotification)) { _ in
            state.checkLogin()
        }
    }
}
