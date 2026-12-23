import Foundation
import WidgetKit
import AppIntents

// Keep the public widget kind stable across upgrades and both build modes.
enum NativeLink {
    static let kind = flowKind
    static let changed = Notification.Name(kind + ".plate.ready.v2")
    static let waiting = Notification.Name(kind + ".plate.waiting.v2")
    #if !HOST_ONLY
    static func options(_ value: FlowSettings) -> [Bool] {
        [value.bars, value.battery, value.labels, value.timestamp]
    }
    static func key(_ family: WidgetFamily, _ settings: FlowSettings) -> String {
        String(family.rawValue) + "-" + options(settings).map { $0 ? "1" : "0" }.joined()
    }
    #endif
    static func parse(_ message:String) -> (TileSize, [Bool])? {
        let fields = message.split(separator:"-", omittingEmptySubsequences:false)
        guard fields.count == 2, let family = Int(fields[0]),
              let size = TileSize.allCases.first(where: { $0.family.rawValue == family }),
              fields[1].count == 4, fields[1].allSatisfy({ $0 == "0" || $0 == "1" }) else { return nil }
        return (size, fields[1].map { $0 == "1" })
    }
}

// A preference cache contains only the plate's four display options. It never
// contains sensor data. A one-shot URL or new timeline is more recent than
// WidgetInfo during an edit, which may still describe the previous archive.
struct PlateSettings: Codable, Equatable {
    let family: String
    let flags:[Bool]
    init?(size:TileSize, flags:[Bool]?) {
        guard let flags, flags.count == 4 else { return nil }
        self.family = size.rawValue
        self.flags = flags
    }
    func options(for size:TileSize) -> [Bool]? {
        size.rawValue == family && flags.count == 4 ? flags : nil
    }
}
