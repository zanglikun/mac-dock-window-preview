import ApplicationServices
import AppKit

struct WindowDescriptor: Sendable {
    let id: CGWindowID
    let title: String
    let frame: CGRect
}

struct WindowPreview: Identifiable {
    enum ID: Hashable {
        case accessible(AXUIElement)
        case visible(CGWindowID)
    }

    let id: ID
    let title: String
    let isMinimized: Bool
    let image: NSImage?

    func activate(in pid: pid_t) -> Bool {
        guard case let .accessible(target) = id,
              let app = NSRunningApplication(processIdentifier: pid) else { return false }
        var minimized: CFTypeRef?
        AXUIElementCopyAttributeValue(target, kAXMinimizedAttribute as CFString, &minimized)
        if (minimized as? Bool) ?? isMinimized {
            let restored = AXUIElementSetAttributeValue(target, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
            guard restored == .success else { return false }
        }
        let main = AXUIElementSetAttributeValue(target, kAXMainAttribute as CFString, kCFBooleanTrue)
        let raised = AXUIElementPerformAction(target, kAXRaiseAction as CFString)
        guard main == .success || raised == .success else { return false }
        return app.isActive || app.activate(options: [])
    }
}

struct AccessibleWindow {
    let element: AXUIElement
    let signature: WindowSignature
    let minimized: Bool
}

struct WindowInventory {
    let windows: [AccessibleWindow]
    let preferred: AXUIElement?

    static func read(pid: pid_t) async -> Self {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.35)
        let attributes = [kAXWindowsAttribute, kAXFocusedWindowAttribute, kAXMainWindowAttribute]
        guard let values = attributesOf(app, attributes), let elements = values[0] as? [AXUIElement] else {
            return Self(windows: [], preferred: nil)
        }
        let windows = elements.compactMap(readWindow)
        let preferred = values.dropFirst().first { CFGetTypeID($0) == AXUIElementGetTypeID() }.map { $0 as! AXUIElement }
        return Self(windows: windows, preferred: preferred)
    }

    private static func readWindow(_ element: AXUIElement) -> AccessibleWindow? {
        guard !Task.isCancelled else { return nil }
        AXUIElementSetMessagingTimeout(element, 0.35)
        let attributes = [kAXTitleAttribute, kAXPositionAttribute, kAXSizeAttribute, kAXMinimizedAttribute, kAXSubroleAttribute]
        guard let info = attributesOf(element, attributes),
              let title = WindowSelection.normalizedTitle(info[0] as? String) else { return nil }
        let minimized = info[3] as? Bool == true
        let frame: CGRect
        if minimized {
            guard info[4] as? String == kAXStandardWindowSubrole else { return nil }
            frame = .null
        } else {
            var point = CGPoint.zero
            var size = CGSize.zero
            guard CFGetTypeID(info[1]) == AXValueGetTypeID(), CFGetTypeID(info[2]) == AXValueGetTypeID(),
                  AXValueGetValue(info[1] as! AXValue, .cgPoint, &point),
                  AXValueGetValue(info[2] as! AXValue, .cgSize, &size) else { return nil }
            frame = CGRect(origin: point, size: size)
        }
        return AccessibleWindow(element: element, signature: WindowSignature(title: title, frame: frame), minimized: minimized)
    }

    private static func attributesOf(_ element: AXUIElement, _ attributes: [String]) -> [CFTypeRef]? {
        var result: CFArray?
        guard AXUIElementCopyMultipleAttributeValues(element, attributes as CFArray, [], &result) == .success,
              let values = result as? [CFTypeRef], values.count == attributes.count else { return nil }
        return values
    }

    func cards(visible: [WindowDescriptor], images: [CGWindowID: NSImage]) -> [WindowPreview] {
        let accessible = windows.filter { !$0.minimized }
        let signatures = accessible.map(\.signature)
        let matches = visible.map { WindowSignature(title: $0.title, frame: $0.frame).match(in: signatures) }
        let uses = Dictionary(grouping: matches.compactMap { $0 }, by: { $0 })
        let cards = zip(visible, matches).map { descriptor, index in
            let target = index.flatMap { uses[$0]?.count == 1 ? accessible[$0].element : nil }
            return WindowPreview(id: target.map(WindowPreview.ID.accessible) ?? .visible(descriptor.id), title: descriptor.title, isMinimized: false, image: images[descriptor.id])
        }
        return cards + windows.filter(\.minimized).map {
            WindowPreview(id: .accessible($0.element), title: $0.signature.title, isMinimized: true, image: nil)
        }
    }
}
