import AppKit

// The Finder window is 600 x 320 points. Leave both icon names and all hit
// targets to Finder. The TIFF contains matched standard and Retina artwork.
@main struct InstallArt {
    static func main() throws {
        let size=NSSize(width:600,height:320)
        let picture=NSImage(size:size)
        for scale in [1,2] {
            let pixels=NSBitmapImageRep(bitmapDataPlanes:nil, pixelsWide:600*scale, pixelsHigh:320*scale,
                bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,
                bytesPerRow:0,bitsPerPixel:0)!
            pixels.size=size
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:pixels)
            let area=NSRect(origin:.zero,size:size)
            NSGradient(starting:NSColor(white:0.92,alpha:1),ending:NSColor(white:0.995,alpha:1))!.draw(in:area,angle:90)
            func centered(_ text:String, at y:CGFloat, font:NSFont, tone:CGFloat) {
                let attrs:[NSAttributedString.Key:Any]=[.font:font,.foregroundColor:NSColor(white:tone,alpha:1)]
                let label=NSAttributedString(string:text,attributes:attrs)
                label.draw(at:NSPoint(x:(size.width-label.size().width)/2,y:y))
            }
            centered("PowerSankey Live",at:252,font:.systemFont(ofSize:24,weight:.semibold),tone:0.13)
            let arrow=NSBezierPath()
            arrow.lineWidth=4
            arrow.lineCapStyle = .round
            arrow.lineJoinStyle = .round
            arrow.move(to:NSPoint(x:264,y:164))
            arrow.line(to:NSPoint(x:336,y:164))
            arrow.move(to:NSPoint(x:319,y:181))
            arrow.line(to:NSPoint(x:336,y:164))
            arrow.line(to:NSPoint(x:319,y:147))
            NSColor(white:0.4,alpha:1).setStroke()
            arrow.stroke()
            centered("将应用拖到「应用程序」文件夹",at:38,font:.systemFont(ofSize:14,weight:.medium),tone:0.23)
            centered("Drag the app to Applications",at:19,font:.systemFont(ofSize:12),tone:0.37)
            NSGraphicsContext.restoreGraphicsState()
            picture.addRepresentation(pixels)
        }
        try picture.tiffRepresentation!.write(to:URL(fileURLWithPath:CommandLine.arguments[1]))
    }
}
