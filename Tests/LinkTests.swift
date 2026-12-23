import AppKit
import WidgetKit

@main struct LinkTests {
    static let first = CGRect(x:8,y:215,width:360,height:180)
    static let other = CGRect(x:1144,y:221,width:360,height:180)
    static func window(_ id:Int, _ rect:CGRect, _ title:String?, pid:Int=110, visible:Bool=true) -> PlateWindow? {
        var info:[String:Any] = [
            kCGWindowNumber as String:NSNumber(value:id),
            kCGWindowOwnerPID as String:NSNumber(value:pid),
            kCGWindowIsOnscreen as String:visible,
            kCGWindowLayer as String:CGWindowLevelForKey(.desktopIconWindow) + 2,
            kCGWindowBounds as String:rect.dictionaryRepresentation
        ]
        if let title { info[kCGWindowName as String] = title }
        return PlateWindow(info:info,desktopHeight:982,ownerPID:110)
    }
    static func main() throws {
        precondition(NativeLink.kind == "PowerSankey.Branches.Flow")
        precondition(window(70,first,"widget::" + NativeLink.kind)?.identified == true)
        let named = window(70,first,"实时功率流")!
        let legacy = window(70,first,"功率流")!
        let hidden = window(70,first,nil)!
        let sibling = window(71,other,nil)!
        precondition(named.isLiveTitle && legacy.identified && !legacy.isLiveTitle && !hidden.identified)
        precondition(window(70,first,"天气") == nil && window(70,first,"实时功率流",pid:42) == nil)
        precondition(window(70,CGRect(x:0,y:0,width:1512,height:982),nil) == nil)
        let saved = PlateBinding(id:70,pid:110,launched:100)
        let restored = try JSONDecoder().decode(PlateBinding.self,from:JSONEncoder().encode(saved))
        func target(_ items:[PlateWindow], _ click:CGPoint?=nil, _ binding:PlateBinding?=nil, start:Double=100) -> CGWindowID? {
            Target.choose(items,size:.medium,click:click,binding:binding,start:start)?.number
        }
        precondition(target([sibling,hidden]) == nil)
        precondition(target([sibling,named]) == 70)
        precondition(target([sibling,legacy]) == 70)
        precondition(target([sibling,hidden],CGPoint(x:50,y:700)) == 70)
        precondition(target([sibling,hidden],nil,restored) == 70)
        precondition(target([sibling,hidden],nil,restored,start:101) == nil)
        precondition(target([sibling],nil,restored) == nil)
        precondition(target([window(70,first,nil,visible:false)!],nil,restored) == nil)
        let resized = window(70,CGRect(x:10,y:40,width:180,height:180),nil)!
        precondition(target([resized],nil,restored) == nil)
        precondition(Target.choose([resized],size:.small,click:nil,binding:saved,start:100)?.size == .small)
        precondition(hidden.frame == CGRect(x:16,y:595,width:344,height:164))
        let screen = CGRect(x:0,y:0,width:1512,height:982)
        var old = PlateBinding(id:123,pid:99,launched:12)
        old.anchor = PlateAnchor(frame:hidden.frame,screens:[screen])
        let prior = try JSONDecoder().decode(PlateBinding.self,from:JSONEncoder().encode(old))
        func afterLogin(_ windows:[PlateWindow], _ screens:[CGRect] = [screen]) -> CGWindowID? {
            Target.choose(windows,size:.medium,click:nil,binding:prior,start:100,screens:screens,allowRestore:true)?.number
        }
        // The companion can start before the desktop or the native widget.
        precondition(afterLogin([]) == nil)
        precondition(afterLogin([sibling]) == nil)
        precondition(afterLogin([sibling,hidden]) == 70)
        precondition(afterLogin([sibling,window(72,first,nil)!,hidden]) == nil)
        precondition(afterLogin([hidden],[CGRect(x:0,y:0,width:1920,height:1080)]) == nil)
        precondition(afterLogin([hidden,window(73,other,"实时功率流")!]) == 73)
        precondition(afterLogin([window(70,first,nil,visible:false)!]) == nil)
        precondition(afterLogin([window(70,first.offsetBy(dx:20,dy:0),nil)!]) == nil)
        precondition(Target.choose([hidden],size:.medium,click:nil,binding:prior,start:100,screens:[screen]) == nil)
        // A new window in the same session must not inherit a removed tile.
        let same = PlateBinding(id:71,pid:110,launched:100,anchor:old.anchor)
        precondition(Target.choose([hidden],size:.medium,click:nil,binding:same,start:100,
                                   screens:[screen],allowRestore:true) == nil)
        let legacyData = Data(#"{"id":70,"pid":110,"launched":100}"#.utf8)
        let migrated = try JSONDecoder().decode(PlateBinding.self,from:legacyData)
        precondition(migrated.anchor == nil && migrated.matches(hidden,100))
        print("PASS login restoration, delayed desktop, previous preference format, ambiguous and moved slots.")
        for size in TileSize.allCases {
            for bits in 0..<16 {
                let config = FlowSettings()
                config.bars = bits&8 != 0
                config.battery = bits&4 != 0
                config.labels = bits&2 != 0
                config.timestamp = bits&1 != 0
                let encoded = NativeLink.key(size.family,config)
                let decoded = NativeLink.parse(encoded)!
                let flags = [config.bars, config.battery, config.labels, config.timestamp]
                precondition(decoded.0 == size && decoded.1 == flags)
                let cache = PlateSettings(size:size,flags:flags)!
                let disk = try JSONDecoder().decode(PlateSettings.self,from:JSONEncoder().encode(cache))
                precondition(disk.options(for:size) == flags)
                precondition(disk.options(for:size == .small ? .medium : .small) == nil)
            }
        }
        for s in ["1-","1-xyz0","-1-0111","1-01110","9-0111","3-xxxx",""] {
            precondition(NativeLink.parse(s) == nil)
        }
        precondition(PlateSettings(size:.medium,flags:[true,true]) == nil)
        print("PASS 48 plate settings, geometry, click, same-session restore, owner, removal and wrong-target checks.")
    }
}
