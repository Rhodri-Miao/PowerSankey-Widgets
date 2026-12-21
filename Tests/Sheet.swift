import SwiftUI
import WidgetKit
import AppKit

// Only the preview sheet draws an outline around each widget. The desktop
// supplies the widget's actual background, clipping and corner geometry.
@main struct LayoutSheet {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let t=Calendar.current.date(bySettingHour:9,minute:41,second:0,of:Date())!
        let example=Power(["system":21.5,"adapter":15.0,"battery":-6.5,"plugged":1,"chip":10.5,"chipComplete":1,
                          "display":2.3,"other":8.7,"percent":76,"cpu":4.2,"gpu":3.5,"dram":2.0,
                          "ane":0.1,"stamp":NSNumber(value:t.timeIntervalSince1970)])
        func pane(_ family:WidgetFamily,_ bars:Bool=false)->some View {
            PowerFace(data:example,family:family,useBars:bars)
                .padding(16)
                .frame(width:family == .systemSmall ? 164 : 344,height:family == .systemLarge ? 344 : 164)
                .background(RoundedRectangle(cornerRadius:28,style:.continuous).fill(Color.primary.opacity(0.085)))
                .overlay(RoundedRectangle(cornerRadius:28,style:.continuous).strokeBorder(.primary.opacity(0.11),lineWidth:0.75))
        }
        func save<V:View>(_ content:V,name:String) throws {
            let image=ImageRenderer(content:content)
            image.scale=2
            guard let cg=image.cgImage else {fatalError("Preview failed")}
            let bitmap=NSBitmapImageRep(cgImage:cg)
            try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/"+name+".png"))
        }
        let pair=HStack(spacing:16) {
            VStack(alignment:.leading,spacing:10) {
                Text("无叶树枝").font(.headline).padding(.leading,10)
                pane(.systemMedium)
            }
            VStack(alignment:.leading,spacing:10) {
                Text("功率条").font(.headline).padding(.leading,10)
                pane(.systemMedium,true)
            }
        }.padding(20).background(Color(white:0.075)).environment(\.colorScheme,.dark)
        try save(pair,name:"PowerSankey-styles")
        let composition=VStack(alignment:.leading,spacing:16) {
            HStack(alignment:.firstTextBaseline) {
                Text("PowerSankey Widgets").font(.title)
                Spacer()
                Text("小组件排版预览").font(.body).foregroundStyle(.secondary)
            }
            HStack(spacing:16) {
                VStack(spacing:16) {
                    HStack(spacing:16) {pane(.systemSmall);pane(.systemSmall,true)}
                    pane(.systemMedium)
                }
                pane(.systemLarge)
            }
            HStack(spacing:16) {
                pane(.systemMedium,true)
                VStack(alignment:.leading,spacing:7){
                    Text("切换显示方式").font(.headline)
                    Text("右键点小组件，打开编辑面板。打开「使用功率条」可比较各项用电，关闭后恢复桑基图。")
                        .font(.body).lineSpacing(3).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                }.padding(.horizontal,14).frame(width:344,alignment:.leading)
            }
            Text("两种样式使用同一组示例数据。桌面上的玻璃背景由 macOS 提供。")
                .font(.callout).foregroundStyle(.secondary)
        }.frame(width:704).padding(24).background(Color.white).environment(\.colorScheme,.light)
        try save(composition,name:"PowerSankey-layout")
    }
}
