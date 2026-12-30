import CoreGraphics
import Foundation

enum DockGeometry {
    static func hotZone(in screen: CGRect, orientation: String, depth: CGFloat) -> CGRect {
        switch orientation {
        case "left":
            return CGRect(x: screen.minX, y: screen.minY, width: depth, height: screen.height)
        case "right":
            return CGRect(x: screen.maxX - depth, y: screen.minY, width: depth, height: screen.height)
        default:
            return CGRect(x: screen.minX, y: screen.minY, width: screen.width, height: depth)
        }
    }
}

struct PanelLayout: Equatable {
    static let cardWidth: CGFloat = 216
    static let cardHeight: CGFloat = 164
    static let spacing: CGFloat = 12
    static let horizontalPadding: CGFloat = 14
    static let headerHeight: CGFloat = 48
    static let bottomPadding: CGFloat = 14

    let columns: Int
    let totalRows: Int
    let visibleRows: Int
    let size: CGSize

    static func make(windowCount: Int) -> PanelLayout {
        let count = max(1, windowCount)
        let columns = min(count, 4)
        let totalRows = Int(ceil(Double(count) / Double(columns)))
        let visibleRows = min(totalRows, 2)
        let width = horizontalPadding * 2
            + CGFloat(columns) * cardWidth
            + CGFloat(max(0, columns - 1)) * spacing
        let height = headerHeight
            + CGFloat(visibleRows) * cardHeight
            + CGFloat(max(0, visibleRows - 1)) * spacing
            + bottomPadding

        return PanelLayout(
            columns: columns,
            totalRows: totalRows,
            visibleRows: visibleRows,
            size: CGSize(width: width, height: height)
        )
    }
}
