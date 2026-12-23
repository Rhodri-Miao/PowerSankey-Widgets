import Foundation
import WidgetKit

enum TileSize: String, CaseIterable {
    case small, medium, large
    var name: String {
        switch self { case .small: "小号"; case .medium: "中号"; case .large: "大号" }
    }
    var family: WidgetFamily {
        switch self { case .small: .systemSmall; case .medium: .systemMedium; case .large: .systemLarge }
    }
    var dimensions: CGSize { CGSize(width: self == .small ? 164 : 344, height: self == .large ? 344 : 164) }
}
