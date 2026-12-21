import SwiftUI

struct FlowDiagram:View {
    let data:Power
    let small:Bool,large:Bool,showLabels:Bool,useBars:Bool
    var labelFont:Font {large ? .body : small ? .subheadline : .callout}
    func reading(_ r:Rail) -> String {
        r.label(compact:small) + (small || r.watts==nil ? "" : " W")
    }
    var body:some View {
        GeometryReader { proxy in
            let size=proxy.size
            let h=max(0,size.height)
            let narrow=small || size.width<248
            let input=useBars ? data.inputs : Array(data.inputs.reversed())
            let output=data.outputs(limit:large || (!narrow && h>=102) ? 6 : h>=93 ? 5 : h>=72 ? 4 : 3)
            let total=flowTotal(data,input,output)
            let amount=showLabels && (input.count>1 || data.charging)
            let gap:CGFloat=narrow ? 5 : large ? 11 : 9
            let wideValues=output.contains{ $0.lowerBound || ($0.watts ?? 0) >= 99.95 }
            let numbers:CGFloat=narrow ? (wideValues ? 35 : 28) : (large ? 53 : 48)+(wideValues ? 16 : 0)
            let title:CGFloat=narrow ? 17 : large ? 57 : 52
            let trailing:CGFloat=title+(showLabels ? numbers+(narrow ? 2 : 6) : 0)
            let row=h/CGFloat(max(1,output.count))
            if useBars {
                let headerSource=narrow || (input.count==1 && !amount)
                let source:CGFloat=amount ? (large ? 65 : 59) : (large ? 42 : 37)
                let x:CGFloat=headerSource ? 0 : source+gap+5
                let inStep=h/CGFloat(max(1,input.count))
                ZStack(alignment:.topLeading) {
                    if !headerSource {
                        ForEach(Array(input.enumerated()),id:\.element.id) {idx,r in
                            sourceLabel(r,narrow:narrow,amount:amount)
                                .frame(width:source).position(x:source/2,y:inStep*(CGFloat(idx)+0.5))
                        }
                        Rectangle().fill(.primary.opacity(0.16))
                            .frame(width:0.5,height:max(0,h-12)).position(x:source+4,y:h/2)
                    }
                    ForEach(Array(output.enumerated()),id:\.element.id) {idx,r in
                        barRow(r,narrow:narrow,title:title,numbers:numbers,total:total)
                            .frame(width:max(0,size.width-x)).position(x:(size.width+x)/2,y:row*(CGFloat(idx)+0.5))
                    }
                }.frame(width:size.width,height:h,alignment:.topLeading)
            } else {
                let wideInput=input.contains{ ($0.watts ?? 0)>=99.95 }
                let source:CGFloat=narrow ? 18 : (amount || input.count>1 ? (large ? 56 : 49)+(wideInput && amount ? 8 : 0) : (large ? 42 : 37))
                let x=source+(narrow ? 6 : 10)
                let far=size.width-trailing-(narrow ? 5 : 7)
                let tree=BranchTree(input:input,output:output,total:total,span:max(1,far-x),
                                    height:h,small:narrow,large:large)
                ZStack(alignment:.topLeading) {
                    BranchInk(tree:tree)
                        .position(x:x+tree.span/2,y:h/2)
                    ForEach(Array(input.enumerated()),id:\.element.id) {idx,r in
                        Group {
                            if !narrow && (amount || input.count>1) {
                                rootLabel(r,amount:amount)
                            } else {
                                sourceLabel(r,narrow:narrow,amount:false)
                            }
                        }.frame(width:source).position(x:source/2,y:tree.sources[idx])
                    }
                    ForEach(Array(output.enumerated()),id:\.element.id) {idx,r in
                        targetLabel(r,narrow:narrow)
                            .frame(width:trailing).position(x:size.width-trailing/2,y:row*(CGFloat(idx)+0.5))
                    }
                }.frame(width:size.width,height:h,alignment:.topLeading)
            }
        }
    }
    func rootLabel(_ r:Rail,amount:Bool)->some View {
        VStack(spacing:3) {
            HStack(spacing:4) {
                Image(systemName:r.id=="battery" ? data.batteryIcon : r.symbol)
                    .frame(width:large ? 21 : 19)
                Text(verbatim:r.name).fixedSize()
            }
            if amount { number(r) }
        }.font(labelFont).accessibilityElement(children:.ignore)
            .accessibilityLabel("来自\(r.name) \(r.label()) 瓦")
    }
    func sourceLabel(_ r:Rail,narrow:Bool,amount:Bool)->some View {
        VStack(spacing:2) {
            Image(systemName:r.id=="battery" ? data.batteryIcon : r.symbol).font(narrow ? .subheadline : (large ? .title2 : .title3))
            if !narrow {
                Text(verbatim:r.name).font(labelFont).fixedSize()
                if amount {
                    Text(verbatim:reading(r)).monospacedDigit().font(large ? .callout : .subheadline).fixedSize()
                }
            }
        }.accessibilityElement(children:.ignore).accessibilityLabel("来自\(r.name) \(r.label()) 瓦")
    }
    func name(_ r:Rail,narrow:Bool)->some View {
        HStack(spacing:narrow ? 0 : 5) {
            Image(systemName:r.symbol).font(narrow ? .subheadline : (large ? .body : .callout))
                .frame(width:narrow ? 16 : 20)
            if !narrow {
                Text(verbatim:r.name).font(labelFont).fixedSize()
            }
        }
    }
    func number(_ r:Rail)->some View {
        Text(verbatim:reading(r)).font(labelFont).monospacedDigit().fixedSize()
    }
    func targetLabel(_ r:Rail,narrow:Bool)->some View {
        HStack(spacing:0) {
            name(r,narrow:narrow)
            Spacer(minLength:0)
            if showLabels {number(r)}
        }.accessibilityElement(children:.ignore).accessibilityLabel("\(r.name) \(r.label()) 瓦")
    }
    func barRow(_ r:Rail,narrow:Bool,title:CGFloat,numbers:CGFloat,total:Double)->some View {
        HStack(spacing:narrow ? 4 : large ? 11 : 8){
            name(r,narrow:narrow).frame(width:title,alignment:.leading)
            GeometryReader { box in
                let ratio=CGFloat(total>0 ? min(1,max(0,(r.watts ?? 0)/total)) : 0)
                ZStack(alignment:.leading){
                    Capsule().fill(.primary.opacity(r.watts==nil ? 0 : 0.13))
                    if ratio>0 {
                        Capsule().fill(.linearGradient(colors:[.primary.opacity(0.52),.primary.opacity(0.86)],startPoint:.leading,endPoint:.trailing))
                            .frame(width:min(box.size.width,max(2.0,box.size.width*ratio)))
                    }
                }
            }.frame(height:narrow ? 4 : large ? 7 : 5)
            if showLabels {number(r).frame(width:numbers,alignment:.trailing)}
        }.accessibilityElement(children:.ignore).accessibilityLabel("\(r.name) \(r.label()) 瓦")
    }
}
