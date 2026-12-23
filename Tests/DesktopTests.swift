import AppKit
import SwiftUI
import WidgetKit

@main struct DesktopTests {
    static func checkPlate() {
        func parse(_ value:String) -> PlateLink? { PlateLink(url:URL(string:value)!, point:.zero) }
        precondition(parse("powersankeylive://desktop/0111")?.flags == [false,true,true,true])
        for value in ["other://desktop/0111", "powersankeylive://unrelated/1111",
                      "powersankeylive://desktop/111", "powersankeylive://desktop/000x"] {
            precondition(parse(value) == nil)
        }
        for size in TileSize.allCases {
            let frame = CGRect(origin:CGPoint(x:16,y:225), size:size.dimensions)
            let bounds = CGRect(x:frame.minX-8, y:982-frame.maxY-8, width:frame.width+16, height:frame.height+16)
            var info: [String:Any] = [
                kCGWindowNumber as String: NSNumber(value:204),
                kCGWindowOwnerPID as String: NSNumber(value:20),
                kCGWindowIsOnscreen as String: true,
                kCGWindowName as String: "实时功率流",
                kCGWindowLayer as String: CGWindowLevelForKey(.desktopIconWindow) + 2,
                kCGWindowBounds as String: bounds.dictionaryRepresentation
            ]
            func read(_ pid:pid_t = 20) -> PlateWindow? { PlateWindow(info:info, desktopHeight:982, ownerPID:pid) }
            precondition(read()?.frame == frame && read()?.size == size && read()?.visible == true)
            precondition(read(3) == nil)
            info[kCGWindowName as String] = "天气"
            precondition(read() == nil)
            info[kCGWindowName as String] = nil
            info[kCGWindowAlpha as String] = 0.0
            precondition(read()?.visible == false)
            info[kCGWindowLayer as String] = Int32(0)
            precondition(read() == nil)
        }
    }

    @MainActor static func main() {
        _ = NSApplication.shared
        checkPlate()
        let model = DesktopModel()
        model.sample = Power.sample
        var count = 0
        for size in TileSize.allCases {
            var rasters = Set<Data>()
            for flags in 0..<8 {
                model.settings = Preferences(size:size, bars:flags&1 != 0, timestamp:flags&4 != 0)
                model.stale = flags&2 != 0
                let view = DesktopFace(model:model).frame(width:size.dimensions.width,height:size.dimensions.height)
                let renderer = ImageRenderer(content:view)
                renderer.scale = 2
                guard let image = renderer.cgImage, let data = image.dataProvider?.data else { fatalError("No image") }
                precondition(image.width == Int(size.dimensions.width*2) && image.height == Int(size.dimensions.height*2))
                rasters.insert(data as Data)
                count += 1
            }
            precondition(rasters.count == 8, "Check chart, stale indicator and timestamp for \(size)")
        }
        print("PASS plate validation and \(count) desktop renderings.")
    }
}
