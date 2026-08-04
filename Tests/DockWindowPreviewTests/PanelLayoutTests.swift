import CoreGraphics
import Foundation

@main
enum PanelLayoutChecks {
    static func main() {
        checkOneWindow()
        checkFourWindows()
        checkManyWindows()
        checkWindowSelection()
        checkStableWindowOrdering()
        checkWindowCycling()
        checkBlankThumbnailDetection()
        print("Layout and window-filter checks passed")
    }

    private static func checkOneWindow() {
        let layout = PanelLayout.make(windowCount: 1)
        precondition(layout.columns == 1)
        precondition(layout.totalRows == 1)
        precondition(layout.visibleRows == 1)
    }

    private static func checkFourWindows() {
        let layout = PanelLayout.make(windowCount: 4)
        precondition(layout.columns == 4)
        precondition(layout.totalRows == 1)
        precondition(layout.visibleRows == 1)
    }

    private static func checkManyWindows() {
        let layout = PanelLayout.make(windowCount: 13)
        precondition(layout.columns == 4)
        precondition(layout.totalRows == 4)
        precondition(layout.visibleRows == 2)
    }

    private static func checkWindowSelection() {
        let frame = CGRect(x: 20, y: 30, width: 800, height: 600)
        precondition(WindowSelection.isEligible(
            title: "正常窗口",
            frame: frame,
            alpha: 1
        ))
        precondition(!WindowSelection.isEligible(
            title: "   ",
            frame: frame,
            alpha: 1
        ))
        precondition(!WindowSelection.isEligible(
            title: "透明辅助窗",
            frame: frame,
            alpha: 0.01
        ))
        precondition(!WindowSelection.isEligible(
            title: "过小的辅助窗口",
            frame: CGRect(x: 500, y: 500, width: 100, height: 70),
            alpha: 1
        ))
        precondition(WindowSelection.framesMatch(
            frame,
            CGRect(x: 28, y: 38, width: 808, height: 608)
        ))
        precondition(!WindowSelection.framesMatch(
            frame,
            CGRect(x: 50, y: 30, width: 800, height: 600)
        ))
    }

    private static func checkBlankThumbnailDetection() {
        precondition(!ThumbnailQuality.isUseful(solidImage(gray: 1)))
        precondition(!ThumbnailQuality.isUseful(solidImage(gray: 0)))
        precondition(ThumbnailQuality.isUseful(splitImage()))
    }

    private static func checkStableWindowOrdering() {
        precondition(WindowOrdering.preservingExistingOrder(
            current: [2, 1],
            previous: [1, 2]
        ) == [1, 2])
        precondition(WindowOrdering.preservingExistingOrder(
            current: [2, 3, 1],
            previous: [1, 2]
        ) == [1, 2, 3])
        precondition(WindowOrdering.preservingExistingOrder(
            current: [3, 2],
            previous: [1, 2, 3]
        ) == [2, 3])
    }

    private static func checkWindowCycling() {
        let ids = [1, 2, 3]
        precondition(WindowOrdering.adjacentID(
            in: ids,
            current: 1,
            reverse: false
        ) == 2)
        precondition(WindowOrdering.adjacentID(
            in: ids,
            current: 3,
            reverse: false
        ) == 1)
        precondition(WindowOrdering.adjacentID(
            in: ids,
            current: 1,
            reverse: true
        ) == 3)
        precondition(WindowOrdering.adjacentID(
            in: [],
            current: nil as Int?,
            reverse: false
        ) == nil)
    }

    private static func solidImage(gray: CGFloat) -> CGImage {
        let context = CGContext(
            data: nil,
            width: 32,
            height: 24,
            bitsPerComponent: 8,
            bytesPerRow: 32 * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(red: gray, green: gray, blue: gray, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 32, height: 24))
        return context.makeImage()!
    }

    private static func splitImage() -> CGImage {
        let context = CGContext(
            data: nil,
            width: 32,
            height: 24,
            bitsPerComponent: 8,
            bytesPerRow: 32 * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(red: 0.1, green: 0.3, blue: 0.8, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 16, height: 24))
        context.setFillColor(red: 0.9, green: 0.2, blue: 0.1, alpha: 1)
        context.fill(CGRect(x: 16, y: 0, width: 16, height: 24))
        return context.makeImage()!
    }
}
