import SwiftUI
import AppKit

// Render an original branch glyph for this companion, independent of upstream artwork.
@main struct Icon {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let power = Power(["adapter":15,"battery":-6.5,"plugged":1,"system":21.5,
                           "chip":10.5,"display":2.3,"other":8.7])
        let tree = BranchTree(input:Array(power.inputs.reversed()),output:power.outputs(limit:3),
                              total:21.5,span:129,height:123,small:false,large:true)
        let tile = RoundedRectangle(cornerRadius:46,style:.continuous)
        let artwork = ZStack {
            tile.fill(LinearGradient(colors:[Color(white:0.27),Color(white:0.04)],
                                     startPoint:.topLeading,endPoint:.bottomTrailing))
                .overlay(tile.strokeBorder(.white.opacity(0.4),lineWidth:1.5))
                .shadow(color:.black.opacity(0.28),radius:5,y:5)
            BranchInk(tree:tree).scaleEffect(1.19)
        }.frame(width:210,height:210).frame(width:256,height:256)
         .environment(\.colorScheme,.dark)
        for base in [16,32,128,256,512] {
            for scale in [1,2] {
                let renderer = ImageRenderer(content:artwork)
                renderer.scale = CGFloat(base*scale)/256
                let tag = scale == 1 ? "" : "@2x"
                let file = "build/Branches.iconset/icon_\(base)x\(base)\(tag).png"
                guard let image = renderer.cgImage else {fatalError("Icon rendering failed")}
                let png = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])!
                try png.write(to:URL(fileURLWithPath:file))
            }
        }
    }
}
