import Foundation

struct Rail: Identifiable, Sendable {
    let id:String
    let name:String
    let symbol:String
    let watts:Double?
    var lowerBound=false
    init(_ id:String, _ name:String, _ symbol:String, _ watts:Double?, partial:Bool=false){
        self.id=id
        self.name=name
        self.symbol=symbol
        self.watts=watts
        self.lowerBound=partial
    }
    func label(compact:Bool=false) -> String {
        guard let w=watts else { return "—" }
        return (lowerBound ? "≥" : "") + Power.number(w, compact:compact)
    }
}

struct Power:Sendable {
    let metrics:[String:Double]
    init(_ numbers:[String:NSNumber]) { metrics=numbers.mapValues{$0.doubleValue}.filter{$0.value.isFinite} }
    var system:Double? {metrics["system"]}
    var chip:Double? {metrics["chip"]}
    var display:Double? {metrics["display"]}
    var battery:Double? {metrics["battery"]}
    var percent:Double? {metrics["percent"].map{max(0,min(100,$0))}}
    var adapter:Double? {metrics["adapter"]}
    var stamp:Date {Date(timeIntervalSince1970:metrics["stamp"] ?? Date().timeIntervalSince1970)}
    var switching:Bool {metrics["sourceTransition"]==1}
    var charging:Bool {(battery ?? 0)>0.009 && metrics["plugged"] != 0 && !switching}
    var ac:Bool {metrics["plugged"]==1 || (adapter ?? 0)>0.025}
    var hasDischarge:Bool {(battery ?? 0) < -0.009 || metrics["plugged"]==0}
    var incomplete:Bool {metrics["chipComplete"]==0}
    var batteryIcon:String {
        if charging {return "battery.100percent.bolt"}
        let level=Int(((percent ?? 0)/25).rounded())*25
        return "battery.\(level)percent"
    }
    var mode:String {
        if switching {return "供电切换中"}
        if ac && hasDischarge {return "联合供电"}
        if charging {return "正在充电"}
        if ac {return "外接电源"}
        if hasDischarge {return "电池供电"}
        return "等待采样"
    }
    static func number(_ w:Double?,compact:Bool=false) -> String {
        guard let w else {return "—"}
        if w>0 && w<0.05 {return "<0.1"}
        if compact && w>=99.95 {return String(format:"%.0f",w)}
        return String(format:"%.1f",w)
    }
    var totalLabel:String {
        (metrics["derived"]==1 && system != nil ? "≈" : "") + Self.number(system)
    }
    var inputs:[Rail] {
        // When power sources disagree the load sensor may still provide a real total.
        if switching && system != nil {return [Rail("load","整机","laptopcomputer",system)]}
        var rails=[Rail]()
        if ac {rails.append(Rail("adapter","电源","powerplug.fill",adapter))}
        if hasDischarge {rails.append(Rail("battery","电池","battery.100percent",battery.map {max(0,-$0)}))}
        if rails.isEmpty {rails.append(Rail("unknown","供电","bolt",nil))}
        return rails
    }
    var breakdown:[Rail] {
        [Rail("cpu","CPU","cpu",metrics["cpu"]),Rail("gpu","GPU","square.3.layers.3d",metrics["gpu"]),
         Rail("dram","内存","memorychip",metrics["dram"]),Rail("ane","神经引擎","brain",metrics["ane"])]
            .filter{$0.watts != nil}
    }
    func outputs(limit:Int)->[Rail] {
        var rails=[Rail]()
        let chipRail=Rail("chip","芯片","cpu",chip,partial:incomplete)
        if chip != nil {rails.append(chipRail)}
        if let display, display>0.009 {rails.append(Rail("display","内屏","display",display))}
        if let usb=metrics["usb"],usb>0.009 {rails.append(Rail("usb","USB","cable.connector",usb))}
        if let wifi=metrics["wifi"], wifi>0.009 {rails.append(Rail("wifi","无线","wifi",wifi))}
        if let other=metrics["other"],other>0.009 {rails.append(Rail("other","其他","ellipsis",other))}
        if chip == nil && system != nil {
            // The sandbox may only have the total. Keep it distinct from measured components.
            if rails.isEmpty {rails=[Rail("mac","整机","laptopcomputer",system)]}
            else { rails.append(Rail("unavailable","分项","questionmark.circle",nil)) }
        }
        let count=limit-(charging ? 1 : 0)
        if rails.count>count {
            let tail=rails.dropFirst(count-1)
            let merged=tail.allSatisfy{$0.watts != nil} ? tail.compactMap(\.watts).reduce(0,+) : nil
            rails=Array(rails.prefix(count-1)) + [Rail("rest","其余","ellipsis",merged)]
        }
        if charging {rails.append(Rail("charge","充电","battery.100percent.bolt",battery))}
        return rails
    }
    static var sample: Power { Power(["system":18.4,"battery":-18.4,"percent":82,"chip":9.8,"chipComplete":1,"display":3.4,"other":5.2,"adapter":0,"plugged":0,"cpu":5.2,"gpu":2.0,"dram":1.6,"ane":0,"stamp":NSNumber(value:Date().timeIntervalSince1970)]) }
}
