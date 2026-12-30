import AppKit
import Foundation
import SwiftUI

@main
enum PanelLayoutChecks {
    @MainActor static func main() async {
        checkOneWindow()
        checkFourWindows()
        checkManyWindows()
        checkWindowSelection()
        checkWindowIdentity()
        checkDockEdges()
        checkMinimizedCardsAndCache()
        await checkRepeatedHovers()
        checkStableWindowOrdering()
        checkWindowCycling()
        checkBlankThumbnailDetection()
        if CommandLine.arguments.contains("--ui") { checkScrollFollowsSelection() }
        print("Window preview checks passed")
    }

    private static func checkOneWindow() {
        let layout = PanelLayout.make(windowCount: 1)
        precondition(layout.columns == 1)
        precondition(layout.totalRows == 1)
        precondition(layout.visibleRows == 1)
    }

    @MainActor private static func checkRepeatedHovers() async {
        let app = DockApplication(bundleIdentifier: "test.app", name: "Test", processIdentifier: 123, dockFrame: .zero)
        let other = DockApplication(bundleIdentifier: "other.app", name: "Other", processIdentifier: 123, dockFrame: .zero)
        let card = WindowPreview(id: .visible(1), title: "窗口", isMinimized: false, image: nil)
        var cache = HoverPreviewCache()
        var reads = 0
        var hits = 0
        let cold = cache.visit(app, now: 0) { _ in preconditionFailure("unexpected snapshot") } refresh: { reads += 1 }
        await cold.value
        precondition(reads == 1)
        cache.store([], preferredID: nil, for: app, now: 1)
        for _ in 0..<10 {
            let quick = cache.visit(app, now: 2) { snapshot in
                precondition(snapshot.windows.isEmpty)
                hits += 1
            } refresh: { reads += 1 }
            try? await Task.sleep(for: .milliseconds(10))
            quick.cancel()
            await quick.value
        }
        precondition(hits == 10 && reads == 1)

        cache.store([card], preferredID: card.id, for: app, now: 3)
        let start = ContinuousClock.now
        let held = cache.visit(app, now: 4) { snapshot in
            precondition(snapshot.windows.map(\.id) == [card.id] && snapshot.preferredID == card.id)
            hits += 1
        } refresh: {
            precondition(start.duration(to: .now) >= .seconds(2))
            reads += 1
        }
        precondition(hits == 11 && reads == 1)
        await held.value
        precondition(reads == 2)

        for (target, now) in [(other, 5.0), (app, 33.0)] {
            let miss = cache.visit(target, now: now) { _ in preconditionFailure("stale snapshot") } refresh: { reads += 1 }
            await miss.value
        }
        precondition(reads == 4)
        cache.store([], preferredID: nil, for: app, now: 35)
        cache.discard(pid: app.processIdentifier)
        let afterExit = cache.visit(app, now: 36) { _ in preconditionFailure("terminated app snapshot") } refresh: { reads += 1 }
        await afterExit.value
        precondition(reads == 5)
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

    private static func checkDockEdges() {
        let external = CGRect(x: -1200, y: 100, width: 1200, height: 800)
        precondition(DockGeometry.hotZone(in: external, orientation: "left", depth: 90) == CGRect(x: -1200, y: 100, width: 90, height: 800))
        precondition(DockGeometry.hotZone(in: external, orientation: "right", depth: 90) == CGRect(x: -90, y: 100, width: 90, height: 800))
        precondition(DockGeometry.hotZone(in: external, orientation: "bottom", depth: 90) == CGRect(x: -1200, y: 100, width: 1200, height: 90))
    }

    @MainActor private static func checkScrollFollowsSelection() {
        _ = NSApplication.shared
        let model = PreviewModel()
        let cards = (1...10).map { WindowPreview(id: .visible(UInt32($0)), title: "窗口 \($0)", isMinimized: false, image: nil) }
        model.present(applicationName: "窗口切换检查", windows: cards, preferredWindowID: cards[0].id)
        let size = PanelLayout.make(windowCount: cards.count).size
        let panel = NSPanel(contentRect: CGRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        let host = NSHostingView(rootView: PreviewPanelView(model: model))
        panel.contentView = host
        panel.orderFront(nil)
        defer { panel.orderOut(nil) }
        func layout() {
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
            host.layoutSubtreeIfNeeded()
        }
        func scrollView(in view: NSView) -> NSScrollView? {
            if let scroll = view as? NSScrollView { return scroll }
            return view.subviews.lazy.compactMap { scrollView(in: $0) }.first
        }
        layout()
        guard let scroll = scrollView(in: host) else { preconditionFailure("Missing scroll view") }
        let initial = scroll.documentVisibleRect.minY
        for _ in 0..<8 { model.selectAdjacentWindow(reverse: false) }
        layout()
        precondition(model.selectedWindowID == cards[8].id && scroll.documentVisibleRect.minY > initial + 80)
        for _ in 0..<2 { model.selectAdjacentWindow(reverse: false) }
        layout()
        precondition(model.selectedWindowID == cards[0].id && abs(scroll.documentVisibleRect.minY - initial) < 2)
    }

    private static func checkWindowIdentity() {
        let frame = CGRect(x: 0, y: 30, width: 1920, height: 998)
        let chosen = WindowSignature(title: "窗口 B", frame: frame)
        let sameSize = ["窗口 A - Google Chrome - 用户", "窗口 B - Google Chrome - 用户"].map {
            WindowSignature(title: $0, frame: frame)
        }
        precondition(chosen.match(in: sameSize) == 1)
        precondition(chosen.match(in: sameSize.reversed()) == 0)
        precondition(chosen.match(in: [sameSize[1], sameSize[1]]) == nil)
        precondition(chosen.match(in: [sameSize[0]]) == nil)
        precondition(chosen.match(in: [chosen, chosen]) == nil)
        precondition(chosen.match(in: [sameSize[1], chosen]) == 1)
        precondition(chosen.match(in: [WindowSignature(title: "窗口 B2", frame: frame)]) == nil)
    }

    private static func checkBlankThumbnailDetection() {
        precondition(!ThumbnailQuality.isUseful(solidImage(gray: 1)))
        precondition(!ThumbnailQuality.isUseful(solidImage(gray: 0)))
        precondition(ThumbnailQuality.isUseful(splitImage()))
    }

    private static func checkMinimizedCardsAndCache() {
        let frame = CGRect(x: 40, y: 40, width: 600, height: 400)
        let visible = (1...9).map { WindowDescriptor(id: UInt32($0), title: "窗口 \($0)", frame: frame) }
        let minimized = AccessibleWindow(element: AXUIElementCreateSystemWide(), signature: WindowSignature(title: "已最小化窗口", frame: .null), minimized: true)
        let inventory = WindowInventory(windows: [minimized], preferred: nil)
        let cards = inventory.cards(visible: visible, images: [:])
        precondition(cards.count == 10 && cards.last?.isMinimized == true && cards.last?.image == nil)
        precondition(inventory.cards(visible: [], images: [:]).count == 1)
        precondition(WindowOrdering.adjacentID(in: cards.map(\.id), current: cards[7].id, reverse: false) == cards[8].id)

        var cache = ThumbnailCache()
        let image = NSImage(size: CGSize(width: 320, height: 200))
        for descriptor in cache.lookup(visible, pid: 1, now: 0).missing {
            cache.store(descriptor.id == 1 ? nil : image, for: descriptor, pid: 1, now: 0)
        }
        let warm = cache.lookup(visible, pid: 1, now: 3)
        precondition(warm.missing.isEmpty && warm.images.count == 8)
        precondition(inventory.cards(visible: visible, images: warm.images).map(\.id) == cards.map(\.id))
        precondition(cache.lookup(visible, pid: 1, now: 4).missing.map(\.id) == [1])
        precondition(cache.lookup(visible, pid: 2, now: 5).missing.count == 9)
        precondition(cache.lookup(visible, pid: 1, now: 30).missing.count == 9)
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
