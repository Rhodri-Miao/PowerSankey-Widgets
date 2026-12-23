import SwiftUI
import WidgetKit
import AppKit
@main struct Preview {
    // Inspect the same raster sent to WidgetKit. Check the two roots,
    // the centre of each measured tip and the gaps between tips.
    static func checkGeometry(_ cases:[Power]) {
        var count=0
        for (small,large,w,h) in [(true,false,44.0,76.0),(false,false,140.0,101.0),
                                 (true,false,60.0,90.0),(false,true,152.0,190.0)] {
            for power in cases {
                let input=Array(power.inputs.reversed()), output=power.outputs(limit:small ? 4 : large ? 6 : 5)
                let tree=BranchTree(input:input,output:output,total:flowTotal(power,input,output),
                                    span:w,height:h,small:small,large:large)
                precondition(tree.sources.count==input.count)
                let tips=tree.limbs.filter { abs($0.d.x-tree.padding-w)<0.001 }
                let live=output.indices.filter { (output[$0].watts ?? 0)>0 }
                count+=1
                precondition(tips.count==live.count)
                if live.isEmpty {
                    precondition(tree.limbs.isEmpty && tree.image(increasedContrast:false)==nil)
                    continue
                }
                let image=tree.image(increasedContrast:large)!
                precondition(image.width==Int(ceil(tree.width*2)) && image.height==Int(ceil(h*2)))
                let pixels=image.dataProvider!.data!
                let bytes=CFDataGetBytePtr(pixels)!
                func alpha(_ x:Double,_ y:Double) -> Int {
                    Int(bytes[Int(y*2)*image.bytesPerRow+Int(x*2)*4+3])
                }
                for i in output.indices {
                    let y=(Double(i)+0.5)*h/Double(output.count)
                    let x=w+tree.padding
                    let matches=tips.contains{ abs($0.d.y-y)<0.01 }
                    precondition(matches==live.contains(i))
                    precondition((alpha(x-0.35,y)>8)==matches,"Tip \(i) in \(power.mode) \(w)×\(h)")
                    if i>0 {precondition(alpha(x-0.25,Double(i)*h/Double(output.count))==0)}
                }
                for (idx,rail) in input.enumerated() where (rail.watts ?? 0)>0 {
                    precondition(alpha(tree.padding,tree.sources[idx])>10)
                }
                for y in 0..<image.height {
                    precondition(bytes[y*image.bytesPerRow+3]==0)
                    precondition(bytes[(y+1)*image.bytesPerRow-1]==0)
                }
            }
        }
        print("PASS \(count) tree masks, live tips, endpoint alignment, dual roots, missing readings, high contrast and transparent margins.")
    }
    @MainActor static func main() throws {
        _ = NSApplication.shared
        testFreshness()
        let fixture=Power(["system":16.0,"adapter":36.0,"battery":20.0,"plugged":1,"chip":8.0,"display":2.5,"other":5.5,"percent":66,"stamp":1710000000])
        let charge=Power(["system":30.7,"battery":24.2,"adapter":54.9,"plugged":1,"chip":17.4,"display":4.2,"wifi":0.2,"other":8.9,"percent":42,"derived":1,"cpu":12.2,"gpu":4.8,"dram":0.3,"ane":0.1])
        let dual=Power(["system":128.8,"battery":-40.7,"adapter":88.1,"plugged":1,"chip":108.9,"chipComplete":0,"display":2.8,"wifi":0.45,"usb":6.8,"percent":100,"derived":1])
        let partial=Power(["system":23.6,"percent":81,"battery":-23.6,"plugged":0,"usb":2.5])
        let none=Power([:])
        let transition=Power(["system":15.4,"battery":20,"adapter":30,"chip":6,"sourceTransition":1])
        precondition(!transition.charging && transition.inputs.map(\.id)==["load"])
        precondition(transition.outputs(limit:6).allSatisfy{$0.id != "charge"})
        let values=FlowSettings()
        precondition(!values.bars && values.battery && values.labels && values.timestamp)
        precondition(charge.outputs(limit:6).last?.id == "charge")
        precondition(dual.inputs.count == 2 && !dual.charging)
        precondition(partial.chip == nil && partial.metrics["other"] == nil)
        precondition(none.totalLabel == "—")
        for limit in 3...6 {
            let sum=charge.outputs(limit:limit).compactMap(\.watts).reduce(0,+)
            precondition(abs(sum-54.9)<0.001)
            precondition(charge.outputs(limit:limit).count <= limit)
        }
        var count=0
        for family in [WidgetFamily.systemSmall, .systemMedium, .systemLarge] {
            for dark in [false,true] {
                for margin in [CGFloat(16), CGFloat(20)] {
                    let w:CGFloat=family == .systemSmall ? 164 : 344
                    let h:CGFloat=family == .systemLarge ? 344 : 164
                    var results=Set<Data>()
                    for flags in 0..<16 {
                        let c=FlowSettings()
                        c.battery=flags&1 != 0
                        c.labels=flags&2 != 0
                        c.timestamp=flags&4 != 0
                        c.bars=flags&8 != 0
                        let face=PowerFace(data:dual,family:family,showBattery:c.battery,showLabels:c.labels,showTime:c.timestamp,useBars:c.bars,refreshLink:refreshURL)
                            .padding(margin).frame(width:w,height:h)
                            .environment(\.colorScheme,dark ? .dark : .light)
                        let renderer=ImageRenderer(content:face)
                        renderer.scale=2
                        guard let image=renderer.cgImage else{fatalError("no view")}
                        precondition(image.width==Int(2*w) && image.height==Int(2*h))
                        let encoded=NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])!
                        results.insert(encoded)
                        count += 1
                    }
                    precondition(results.count==16, "Every parameter must affect the rendered widget")
                }
            }
        }
        print("PASS: \(count) configurations, distinct views for all 16 parameter combinations, 3 sizes, 2 appearances, 2 margin widths. Charge/dual/partial/no-data tests passed.")
        let six=Power(["system":23.1,"plugged":1,"adapter":32.5,"battery":9.4,"chip":10.3,"display":2.2,"usb":5.1,"other":5.0,"wifi":0.5,"percent":38])
        let stamp=Calendar.current.date(bySettingHour:9,minute:41,second:0,of:Date())!
        let reference=Power(["system":21.5,"adapter":15.0,"battery":-6.5,"plugged":1,"chip":10.5,"chipComplete":1,"display":2.3,"other":8.7,"percent":76,"stamp":NSNumber(value:stamp.timeIntervalSince1970)])
        let only=Power(["system":12.4,"battery":-12.4,"plugged":0,"percent":94])
        let two=Power(["system":12.4,"adapter":12.4,"plugged":1,"chip":10,"other":2.4,"percent":96])
        precondition(reference.mode=="联合供电" && reference.inputs.reversed().map(\.id)==["battery","adapter"])
        let cases=[fixture,.sample,charge,dual,partial,none,fixture,six,reference,only,two,reference,reference]
        let sparse=Power(["system":18,"chip":0,"wifi":0.02,"other":17.98])
        let zero=Power(["system":0,"chip":0])
        checkGeometry([.sample,charge,dual,partial,none,transition,six,sparse,zero,reference,only,two])
        for bars in [false,true] {
        for (idx,d) in cases.enumerated() {
            let light=idx==2 || idx==1
            let p:CGFloat=idx==3 ? 19 : 16
            let row=HStack(alignment:.top,spacing:12) {
                ForEach([WidgetFamily.systemSmall,.systemMedium,.systemLarge],id:\.self){ family in
                    PowerFace(data:d,family:family,showBattery:idx != 6,showLabels:idx != 6,showTime:idx != 6 && idx != 12,useBars:bars,stale:idx >= 11,refreshLink:refreshURL)
                        .padding(p).frame(width:family == .systemSmall ? 164 : 344,height:family == .systemLarge ? 344 : 164)
                        .background(RoundedRectangle(cornerRadius:26,style:.continuous).fill(Color.primary.opacity(0.11)))
                }
            }.padding(8).background(light ? Color(white:0.98) : Color(white:0.07)).environment(\.colorScheme,light ? .light : .dark)
            let r=ImageRenderer(content:row)
            r.scale=2
            guard let cg=r.cgImage else {fatalError("Missing image")}
            let img=NSBitmapImageRep(cgImage:cg)
            try img.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/\(bars ? "bar" : "view")\(idx).png"))
        }
        }
    }
}
