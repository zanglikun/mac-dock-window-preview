import Accessibility
import AppKit
import CoreGraphics
import OSLog
import ScreenCaptureKit
import SwiftUI

enum AppLog {
    static let runtime = Logger(
        subsystem: "com.zanglikun",
        category: "runtime"
    )
}

struct DockApplication: Equatable {
    let bundleIdentifier: String
    let name: String
    let processIdentifier: pid_t
    let dockFrame: CGRect

    static func == (lhs: DockApplication, rhs: DockApplication) -> Bool {
        lhs.bundleIdentifier == rhs.bundleIdentifier
            && lhs.processIdentifier == rhs.processIdentifier
    }
}

struct WindowPreview: Identifiable {
    let id: CGWindowID
    let title: String
    let frame: CGRect
    let image: NSImage?
}

struct WindowDescriptor: Sendable {
    let id: CGWindowID
    let title: String
    let frame: CGRect
}

struct PreviewState {
    let applicationName: String
    let windows: [WindowPreview]
    let isLoading: Bool
    let message: String?

    static let empty = PreviewState(
        applicationName: "",
        windows: [],
        isLoading: false,
        message: nil
    )
}

@MainActor
final class PreviewModel: ObservableObject {
    @Published private(set) var state = PreviewState.empty
    @Published private(set) var selectedWindowID: CGWindowID?

    var onSelect: ((WindowPreview) -> Void)?
    var onQuit: (() -> Void)?

    func beginLoading(applicationName: String) {
        selectedWindowID = nil
        state = PreviewState(
            applicationName: applicationName,
            windows: [],
            isLoading: true,
            message: nil
        )
    }

    func present(
        applicationName: String,
        windows: [WindowPreview],
        preferredWindowID: CGWindowID?
    ) {
        let currentSelection = selectedWindowID.flatMap { selectedID in
            windows.contains { $0.id == selectedID } ? selectedID : nil
        }
        selectedWindowID = currentSelection
            ?? preferredWindowID.flatMap { preferredID in
                windows.contains { $0.id == preferredID } ? preferredID : nil
            }
            ?? windows.first?.id
        state = PreviewState(
            applicationName: applicationName,
            windows: windows,
            isLoading: false,
            message: windows.isEmpty ? "没有找到可预览的窗口" : nil
        )
    }

    func finish(windows: [WindowPreview], preferredWindowID: CGWindowID?) {
        present(
            applicationName: state.applicationName,
            windows: windows,
            preferredWindowID: preferredWindowID
        )
    }

    func resetSelection() {
        selectedWindowID = nil
    }

    @discardableResult
    func selectAdjacentWindow(reverse: Bool) -> Bool {
        guard let nextID = WindowOrdering.adjacentID(
            in: state.windows.map(\.id),
            current: selectedWindowID,
            reverse: reverse
        ) else {
            return false
        }
        selectedWindowID = nextID
        return true
    }

    var selectedWindow: WindowPreview? {
        guard let selectedWindowID else { return nil }
        return state.windows.first { $0.id == selectedWindowID }
    }

    func fail(message: String) {
        selectedWindowID = nil
        state = PreviewState(
            applicationName: state.applicationName,
            windows: [],
            isLoading: false,
            message: message
        )
    }
}

struct PreviewPanelView: View {
    @ObservedObject var model: PreviewModel

    private var layout: PanelLayout {
        PanelLayout.make(windowCount: model.state.windows.count)
    }

    private var columns: [GridItem] {
        Array(
            repeating: GridItem(.fixed(PanelLayout.cardWidth), spacing: PanelLayout.spacing),
            count: layout.columns
        )
    }

    private var compactGrid: some View {
        VStack(alignment: .leading, spacing: PanelLayout.spacing) {
            ForEach(0..<layout.totalRows, id: \.self) { row in
                HStack(spacing: PanelLayout.spacing) {
                    ForEach(0..<layout.columns, id: \.self) { column in
                        let index = row * layout.columns + column
                        if index < model.state.windows.count {
                            let window = model.state.windows[index]
                            WindowCard(
                                window: window,
                                isSelected: model.selectedWindowID == window.id
                            ) {
                                model.onSelect?(window)
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, PanelLayout.horizontalPadding)
        .padding(.bottom, PanelLayout.bottomPadding)
    }

    private var scrollableGrid: some View {
        ScrollView(.vertical, showsIndicators: true) {
            LazyVGrid(columns: columns, spacing: PanelLayout.spacing) {
                ForEach(model.state.windows) { window in
                    WindowCard(
                        window: window,
                        isSelected: model.selectedWindowID == window.id
                    ) {
                        model.onSelect?(window)
                    }
                }
            }
            .padding(.horizontal, PanelLayout.horizontalPadding)
            .padding(.bottom, PanelLayout.bottomPadding)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(model.state.applicationName)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                Spacer()
                if !model.state.windows.isEmpty {
                    Text("\(model.state.windows.count) 个窗口")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                Button {
                    model.onQuit?()
                } label: {
                    Image(systemName: "power.circle.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.red)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("退出 \(model.state.applicationName)")
                .accessibilityLabel("退出 \(model.state.applicationName)")
            }
            .padding(.horizontal, PanelLayout.horizontalPadding)
            .frame(height: PanelLayout.headerHeight)

            Group {
                if model.state.isLoading {
                    Label("正在读取窗口…", systemImage: "ellipsis.circle")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let message = model.state.message {
                    Text(message)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    if layout.totalRows <= layout.visibleRows {
                        compactGrid
                    } else {
                        scrollableGrid
                    }
                }
            }
        }
        .frame(width: layout.size.width, height: layout.size.height)
        .background(.ultraThickMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(.white.opacity(0.16), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.28), radius: 18, y: 8)
    }
}

struct WindowCard: View {
    let window: WindowPreview
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                Group {
                    if let image = window.image {
                        Image(nsImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color.black.opacity(0.12))
                    } else {
                        Image(systemName: "macwindow")
                            .font(.system(size: 32, weight: .light))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color.black.opacity(0.08))
                    }
                }
                .frame(height: 128)
                .clipped()

                Text(window.title)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                    .background(
                        isSelected
                            ? Color.accentColor.opacity(0.18)
                            : Color(nsColor: .controlBackgroundColor).opacity(0.72)
                    )
            }
            .frame(width: PanelLayout.cardWidth, height: PanelLayout.cardHeight)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(
                        isSelected ? Color.accentColor : .white.opacity(0.12),
                        lineWidth: isSelected ? 3 : 1
                    )
            }
        }
        .buttonStyle(.plain)
        .accessibilityValue(isSelected ? "当前选择" : "")
    }
}

final class PreviewPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class PanelController {
    let model = PreviewModel()
    private let panel: PreviewPanel

    init() {
        panel = PreviewPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.contentView = NSHostingView(rootView: PreviewPanelView(model: model))
    }

    var isVisible: Bool { panel.isVisible }
    var frame: CGRect { panel.frame }

    func show(application: DockApplication, windowCount: Int = 1) {
        let size = PanelLayout.make(windowCount: windowCount).size
        let origin = panelOrigin(size: size, dockFrame: application.dockFrame)
        panel.setFrame(CGRect(origin: origin, size: size), display: true)
        panel.orderFrontRegardless()
    }

    func resizeAndReposition(application: DockApplication, windowCount: Int) {
        let size = PanelLayout.make(windowCount: windowCount).size
        let origin = panelOrigin(size: size, dockFrame: application.dockFrame)
        panel.setFrame(CGRect(origin: origin, size: size), display: true)
    }

    func hide() {
        panel.orderOut(nil)
    }

    private func panelOrigin(size: CGSize, dockFrame: CGRect) -> CGPoint {
        guard let screen = screen(containingQuartzPoint: CGPoint(x: dockFrame.midX, y: dockFrame.midY)) else {
            let visible = NSScreen.main?.visibleFrame ?? .zero
            return CGPoint(x: visible.midX - size.width / 2, y: visible.minY + 12)
        }

        let dockRect = appKitRect(fromQuartzRect: dockFrame, on: screen)
        let visible = screen.visibleFrame
        let gap: CGFloat = 10
        var x = dockRect.midX - size.width / 2
        var y = dockRect.maxY + gap

        if dockRect.midX < visible.minX + 100 {
            x = dockRect.maxX + gap
            y = dockRect.midY - size.height / 2
        } else if dockRect.midX > visible.maxX - 100 {
            x = dockRect.minX - size.width - gap
            y = dockRect.midY - size.height / 2
        }

        x = min(max(x, visible.minX + 8), visible.maxX - size.width - 8)
        y = min(max(y, visible.minY + 8), visible.maxY - size.height - 8)
        return CGPoint(x: x, y: y)
    }

    private func screen(containingQuartzPoint point: CGPoint) -> NSScreen? {
        NSScreen.screens.first { screen in
            guard let displayID = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID else {
                return false
            }
            return CGDisplayBounds(displayID).contains(point)
        }
    }

    private func appKitRect(fromQuartzRect rect: CGRect, on screen: NSScreen) -> CGRect {
        guard let displayID = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID else {
            return rect
        }
        let displayBounds = CGDisplayBounds(displayID)
        return CGRect(
            x: screen.frame.minX + rect.minX - displayBounds.minX,
            y: screen.frame.maxY - (rect.minY - displayBounds.minY) - rect.height,
            width: rect.width,
            height: rect.height
        )
    }
}

enum AccessibilityReader {
    private static let systemWide = AXUIElementCreateSystemWide()

    static func requestAccess() -> Bool {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        return AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    static func dockApplication(at point: CGPoint) -> DockApplication? {
        var hitElement: AXUIElement?
        guard AXUIElementCopyElementAtPosition(systemWide, Float(point.x), Float(point.y), &hitElement) == .success,
              var element = hitElement else {
            return nil
        }

        for _ in 0..<8 {
            if stringValue(element, attribute: kAXRoleAttribute) == kAXDockItemRole {
                return application(fromDockElement: element)
            }
            guard let parent: AXUIElement = value(element, attribute: kAXParentAttribute) else {
                break
            }
            element = parent
        }
        return nil
    }

    static func focus(window: WindowPreview, processIdentifier: pid_t) {
        guard let runningApplication = NSRunningApplication(processIdentifier: processIdentifier) else { return }
        runningApplication.activate(options: [])

        let application = AXUIElementCreateApplication(processIdentifier)
        guard let windows: [AXUIElement] = value(application, attribute: kAXWindowsAttribute),
              !windows.isEmpty else {
            return
        }

        let bestMatch = windows.min { lhs, rhs in
            matchScore(lhs, target: window) < matchScore(rhs, target: window)
        }
        guard let target = bestMatch else { return }

        AXUIElementSetAttributeValue(target, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
        AXUIElementSetAttributeValue(target, kAXMainAttribute as CFString, kCFBooleanTrue)
        AXUIElementPerformAction(target, kAXRaiseAction as CFString)
    }

    static func preferredWindowID(
        processIdentifier: pid_t,
        windows: [WindowDescriptor]
    ) -> CGWindowID? {
        guard !windows.isEmpty else { return nil }
        let application = AXUIElementCreateApplication(processIdentifier)
        let focusedWindow: AXUIElement? = value(
            application,
            attribute: kAXFocusedWindowAttribute
        )
        let mainWindow: AXUIElement? = value(
            application,
            attribute: kAXMainWindowAttribute
        )
        guard let target = focusedWindow ?? mainWindow,
              let title = stringValue(target, attribute: kAXTitleAttribute),
              let frame = frameValue(target) else {
            return nil
        }
        return windows.first {
            $0.title == title && WindowSelection.framesMatch($0.frame, frame)
        }?.id
    }

    private static func application(fromDockElement element: AXUIElement) -> DockApplication? {
        let title = stringValue(element, attribute: kAXTitleAttribute) ?? "应用"
        guard let frame = frameValue(element) else { return nil }

        let applicationURL: URL? = value(element, attribute: kAXURLAttribute)
        let bundleIdentifier = applicationURL
            .flatMap { Bundle(url: $0)?.bundleIdentifier }

        let candidates: [NSRunningApplication]
        if let bundleIdentifier {
            candidates = NSRunningApplication
                .runningApplications(withBundleIdentifier: bundleIdentifier)
                .filter { $0.activationPolicy == .regular }
        } else {
            candidates = NSWorkspace.shared.runningApplications.filter { application in
                application.activationPolicy == .regular
                    && application.localizedName == title
            }
        }
        guard let running = candidates.first,
              let identifier = running.bundleIdentifier else {
            return nil
        }

        return DockApplication(
            bundleIdentifier: identifier,
            name: running.localizedName ?? title,
            processIdentifier: running.processIdentifier,
            dockFrame: frame
        )
    }

    private static func matchScore(_ element: AXUIElement, target: WindowPreview) -> CGFloat {
        var score: CGFloat = 0
        let title = stringValue(element, attribute: kAXTitleAttribute) ?? ""
        if title != target.title {
            score += 10_000
        }
        if let frame = frameValue(element) {
            score += abs(frame.minX - target.frame.minX)
            score += abs(frame.minY - target.frame.minY)
            score += abs(frame.width - target.frame.width)
            score += abs(frame.height - target.frame.height)
        } else {
            score += 100_000
        }
        return score
    }

    private static func frameValue(_ element: AXUIElement) -> CGRect? {
        guard let positionValue: AXValue = value(element, attribute: kAXPositionAttribute),
              let sizeValue: AXValue = value(element, attribute: kAXSizeAttribute) else {
            return nil
        }
        var position = CGPoint.zero
        var size = CGSize.zero
        guard AXValueGetValue(positionValue, .cgPoint, &position),
              AXValueGetValue(sizeValue, .cgSize, &size) else {
            return nil
        }
        return CGRect(origin: position, size: size)
    }

    private static func stringValue(_ element: AXUIElement, attribute: String) -> String? {
        value(element, attribute: attribute)
    }

    private static func value<T>(_ element: AXUIElement, attribute: String) -> T? {
        var rawValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &rawValue) == .success else {
            return nil
        }
        return rawValue as? T
    }
}

enum WindowCaptureService {
    static func requestAccess() -> Bool {
        CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess()
    }

    struct Candidate {
        let preview: WindowPreview
        let window: SCWindow
    }

    static func lightweightWindowDescriptors(
        processIdentifier: pid_t
    ) async -> [WindowDescriptor]? {
        let options: CGWindowListOption = [
            .optionOnScreenOnly,
            .excludeDesktopElements
        ]
        guard let windowInfo = CGWindowListCopyWindowInfo(
            options,
            kCGNullWindowID
        ) as? [[String: Any]] else {
            return nil
        }

        return windowInfo.compactMap { info in
            guard let ownerPID = info[kCGWindowOwnerPID as String] as? NSNumber,
                  ownerPID.int32Value == processIdentifier,
                  let windowNumber = info[kCGWindowNumber as String] as? NSNumber,
                  let layer = info[kCGWindowLayer as String] as? NSNumber,
                  layer.intValue == 0,
                  let alpha = info[kCGWindowAlpha as String] as? NSNumber,
                  let title = WindowSelection.normalizedTitle(
                    info[kCGWindowName as String] as? String
                  ),
                  let bounds = info[kCGWindowBounds as String] as? [String: Any] else {
                return nil
            }
            var frame = CGRect.zero
            guard CGRectMakeWithDictionaryRepresentation(bounds as CFDictionary, &frame),
                  WindowSelection.isEligible(
                    title: title,
                    frame: frame,
                    alpha: alpha.doubleValue
                  ) else {
                return nil
            }
            return WindowDescriptor(
                id: CGWindowID(windowNumber.uint32Value),
                title: title,
                frame: frame
            )
        }
    }

    static func windowCandidates(processIdentifier: pid_t) async throws -> [Candidate] {
        let content = try await SCShareableContent.excludingDesktopWindows(
            true,
            onScreenWindowsOnly: true
        )
        return content.windows.compactMap { window in
            guard window.owningApplication?.processID == processIdentifier,
                  window.windowLayer == 0,
                  window.isOnScreen,
                  let title = WindowSelection.normalizedTitle(window.title),
                  WindowSelection.isEligible(
                    title: title,
                    frame: window.frame,
                    alpha: 1
                  ) else {
                return nil
            }
            return Candidate(
                preview: WindowPreview(
                    id: window.windowID,
                    title: title,
                    frame: window.frame,
                    image: nil
                ),
                window: window
            )
        }
    }

    static func capturedPreviews(for candidates: [Candidate]) async throws -> [WindowPreview] {
        guard !candidates.isEmpty else { return [] }
        var previews: [WindowPreview] = []
        previews.reserveCapacity(candidates.count)
        for candidate in candidates {
            try Task.checkCancellation()
            guard let image = try? await thumbnail(for: candidate.window) else { continue }
            try Task.checkCancellation()
            guard ThumbnailQuality.isUseful(image) else { continue }
            previews.append(WindowPreview(
                id: candidate.preview.id,
                title: candidate.preview.title,
                frame: candidate.preview.frame,
                image: NSImage(cgImage: image, size: .zero)
            ))
        }
        return previews
    }

    private static func thumbnail(for window: SCWindow) async throws -> CGImage {
        let filter = SCContentFilter(desktopIndependentWindow: window)
        let configuration = SCStreamConfiguration()
        let targetWidth = 320.0
        let aspectRatio = max(window.frame.width / max(window.frame.height, 1), 0.2)
        configuration.width = Int(targetWidth)
        configuration.height = Int(min(targetWidth / aspectRatio, 400))
        configuration.showsCursor = false
        configuration.ignoreShadowsSingleWindow = true
        return try await SCScreenshotManager.captureImage(
            contentFilter: filter,
            configuration: configuration
        )
    }
}

private let dockKeyboardEventCallback: CGEventTapCallBack = { _, type, event, userInfo in
    guard let userInfo else {
        return Unmanaged.passUnretained(event)
    }
    let coordinator = Unmanaged<DockHoverCoordinator>
        .fromOpaque(userInfo)
        .takeUnretainedValue()
    return MainActor.assumeIsolated {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            coordinator.reenableKeyboardEventTap()
            return Unmanaged.passUnretained(event)
        }
        return coordinator.handleKeyboardEvent(type: type, event: event)
            ? nil
            : Unmanaged.passUnretained(event)
    }
}

@MainActor
final class DockHoverCoordinator {
    private struct PointerSample {
        let appKit: CGPoint
        let quartz: CGPoint
    }

    private struct CachedThumbnail {
        let preview: WindowPreview
        let processIdentifier: pid_t
        let capturedAt: TimeInterval
    }

    private let panelController: PanelController
    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var hoveredApplication: DockApplication?
    private var requestedApplication: DockApplication?
    private var pendingHitTestTask: Task<Void, Never>?
    private var pendingPointer: PointerSample?
    private var lastSignificantPointer: CGPoint?
    private var hitTestDeadline: TimeInterval = 0
    private var hideTask: Task<Void, Never>?
    private var loadTask: Task<Void, Never>?
    private var thumbnailCache: [CGWindowID: CachedThumbnail] = [:]
    private var windowOrderByProcess: [pid_t: [CGWindowID]] = [:]
    private var keyboardEventTap: CFMachPort?
    private var keyboardEventSource: CFRunLoopSource?
    private var isCyclingWindowsWithKeyboard = false
    private var isSuppressedAfterContextClick = false
    private var accessibilityTrusted = false
    private var lastAccessibilityCheckAt: TimeInterval = 0

    private let hitTestSettleDelay: TimeInterval = 0.065
    private let pointerMovementTolerance: CGFloat = 3
    private let loadDelay: TimeInterval = 0.14
    private let hideDelay: TimeInterval = 0.22
    private let cacheLifetime: TimeInterval = 30
    private let accessibilityCheckInterval: TimeInterval = 1
    private let dockHotZones: [CGRect]

    init(panelController: PanelController) {
        self.panelController = panelController
        let dockPreferences = UserDefaults.standard.persistentDomain(forName: "com.apple.dock")
        let dockOrientation = dockPreferences?["orientation"] as? String ?? "bottom"
        let tileSize = (dockPreferences?["tilesize"] as? NSNumber)?.doubleValue ?? 64
        let dockHotZoneDepth = min(max(CGFloat(tileSize + 32), 84), 128)
        dockHotZones = Self.makeDockHotZones(
            orientation: dockOrientation,
            depth: dockHotZoneDepth
        )
        accessibilityTrusted = AXIsProcessTrusted()
        panelController.model.onSelect = { [weak self] window in
            guard let application = self?.requestedApplication else { return }
            AccessibilityReader.focus(
                window: window,
                processIdentifier: application.processIdentifier
            )
            self?.panelController.hide()
        }
        panelController.model.onQuit = { [weak self] in
            self?.quitRequestedApplication()
        }
    }

    func start() {
        let mask: NSEvent.EventTypeMask = [
            .mouseMoved,
            .leftMouseDragged,
            .rightMouseDown,
            .rightMouseDragged,
            .otherMouseDragged
        ]
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in
            MainActor.assumeIsolated {
                if event.type == .rightMouseDown {
                    self?.suppressForContextClick()
                } else {
                    self?.pointerMoved(event: event)
                }
            }
        }
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            MainActor.assumeIsolated {
                if event.type == .rightMouseDown {
                    self?.suppressForContextClick()
                } else {
                    self?.pointerMoved(event: event)
                }
            }
            return event
        }
        installKeyboardEventTapIfNeeded()
        AppLog.runtime.info("Mouse monitors installed")
    }

    private func installKeyboardEventTapIfNeeded() {
        guard accessibilityTrusted, keyboardEventTap == nil else { return }
        let mask = (CGEventMask(1) << CGEventType.keyDown.rawValue)
            | (CGEventMask(1) << CGEventType.keyUp.rawValue)
            | (CGEventMask(1) << CGEventType.flagsChanged.rawValue)
        guard let eventTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: dockKeyboardEventCallback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            AppLog.runtime.error("Unable to install keyboard event tap")
            return
        }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: eventTap, enable: true)
        keyboardEventTap = eventTap
        keyboardEventSource = source
        AppLog.runtime.info("Keyboard event tap installed")
    }

    fileprivate func reenableKeyboardEventTap() {
        guard let keyboardEventTap else { return }
        CGEvent.tapEnable(tap: keyboardEventTap, enable: true)
    }

    fileprivate func handleKeyboardEvent(type: CGEventType, event: CGEvent) -> Bool {
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        if type == .flagsChanged,
           isCyclingWindowsWithKeyboard,
           !event.flags.contains(.maskControl) {
            isCyclingWindowsWithKeyboard = false
            if panelController.isVisible {
                activateSelectedWindow()
            }
            return false
        }

        guard panelController.isVisible else { return false }
        if type == .keyDown,
           keyCode == 48,
           event.flags.contains(.maskControl) {
            guard panelController.model.selectAdjacentWindow(
                reverse: event.flags.contains(.maskShift)
            ) else {
                return false
            }
            isCyclingWindowsWithKeyboard = true
            hideTask?.cancel()
            hideTask = nil
            return true
        }
        if type == .keyUp, keyCode == 48, isCyclingWindowsWithKeyboard {
            return true
        }
        if type == .keyDown, keyCode == 53, isCyclingWindowsWithKeyboard {
            isCyclingWindowsWithKeyboard = false
            panelController.hide()
            return true
        }
        return false
    }

    private func activateSelectedWindow() {
        guard let application = requestedApplication,
              let window = panelController.model.selectedWindow else {
            return
        }
        AccessibilityReader.focus(
            window: window,
            processIdentifier: application.processIdentifier
        )
        panelController.hide()
    }

    private func pointerMoved(event: NSEvent) {
        let now = ProcessInfo.processInfo.systemUptime
        if now - lastAccessibilityCheckAt >= accessibilityCheckInterval {
            accessibilityTrusted = AXIsProcessTrusted()
            lastAccessibilityCheckAt = now
            installKeyboardEventTapIfNeeded()
        }
        guard accessibilityTrusted else {
            if panelController.isVisible {
                panelController.hide()
            }
            return
        }

        let pointer = NSEvent.mouseLocation
        if isSuppressedAfterContextClick {
            panelController.hide()
            if isInDockHotZone(pointer) {
                return
            }
            isSuppressedAfterContextClick = false
        }

        if panelController.isVisible,
           panelController.frame.insetBy(dx: -8, dy: -14).contains(pointer) {
            cancelPendingHitTest()
            hideTask?.cancel()
            hideTask = nil
            return
        }

        guard isInDockHotZone(pointer) else {
            leaveDock()
            return
        }

        let quartzPointer = event.cgEvent?.location
            ?? CGEvent(source: nil)?.location
            ?? .zero
        if let hoveredApplication,
           hoveredApplication.dockFrame.insetBy(dx: -3, dy: -3).contains(quartzPointer) {
            cancelPendingHitTest()
            hideTask?.cancel()
            hideTask = nil
            return
        }

        if hoveredApplication != nil || requestedApplication != nil {
            hoveredApplication = nil
            loadTask?.cancel()
            loadTask = nil
            requestedApplication = nil
            panelController.hide()
        }
        scheduleDockHitTest(
            pointer: PointerSample(appKit: pointer, quartz: quartzPointer),
            now: now
        )
    }

    private func suppressForContextClick() {
        guard isInDockHotZone(NSEvent.mouseLocation) else { return }
        cancelPendingHitTest()
        hideTask?.cancel()
        hideTask = nil
        loadTask?.cancel()
        loadTask = nil
        hoveredApplication = nil
        requestedApplication = nil
        isSuppressedAfterContextClick = true
        panelController.hide()
        AppLog.runtime.info("Preview suppressed for Dock context menu")
    }

    private func scheduleDockHitTest(pointer: PointerSample, now: TimeInterval) {
        pendingPointer = pointer
        if let lastSignificantPointer {
            let dx = pointer.quartz.x - lastSignificantPointer.x
            let dy = pointer.quartz.y - lastSignificantPointer.y
            let toleranceSquared = pointerMovementTolerance * pointerMovementTolerance
            if dx * dx + dy * dy >= toleranceSquared {
                self.lastSignificantPointer = pointer.quartz
                hitTestDeadline = now + hitTestSettleDelay
            }
        } else {
            lastSignificantPointer = pointer.quartz
            hitTestDeadline = now + hitTestSettleDelay
        }

        guard pendingHitTestTask == nil else { return }
        pendingHitTestTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let delay = self.hitTestDeadline - ProcessInfo.processInfo.systemUptime
                if delay > 0 {
                    do {
                        try await Task.sleep(
                            nanoseconds: UInt64(delay * 1_000_000_000)
                        )
                    } catch {
                        return
                    }
                    continue
                }

                guard let pointer = self.pendingPointer else {
                    self.cancelPendingHitTest()
                    return
                }
                self.pendingHitTestTask = nil
                self.pendingPointer = nil
                self.lastSignificantPointer = nil
                self.performDockHitTest(at: pointer)
                return
            }
        }
    }

    private func cancelPendingHitTest() {
        pendingHitTestTask?.cancel()
        pendingHitTestTask = nil
        pendingPointer = nil
        lastSignificantPointer = nil
    }

    private func performDockHitTest(at pointer: PointerSample) {
        let appKitPointer = NSEvent.mouseLocation
        let dx = appKitPointer.x - pointer.appKit.x
        let dy = appKitPointer.y - pointer.appKit.y
        guard isInDockHotZone(appKitPointer),
              dx * dx + dy * dy <= pointerMovementTolerance * pointerMovementTolerance,
              !(panelController.isVisible
                && panelController.frame.insetBy(dx: -8, dy: -14).contains(appKitPointer)) else {
            return
        }

        guard let application = AccessibilityReader.dockApplication(at: pointer.quartz) else {
            hoveredApplication = nil
            requestedApplication = nil
            loadTask?.cancel()
            loadTask = nil
            panelController.hide()
            return
        }

        hideTask?.cancel()
        hideTask = nil
        AppLog.runtime.debug("Dock application detected: \(application.name, privacy: .public)")
        hoveredApplication = application
        show(application: application)
    }

    private func leaveDock() {
        cancelPendingHitTest()
        hoveredApplication = nil

        guard panelController.isVisible || requestedApplication != nil else { return }
        guard hideTask == nil else { return }
        hideTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64((self?.hideDelay ?? 0.22) * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            let pointer = NSEvent.mouseLocation
            guard !self.panelController.frame.contains(pointer),
                  self.hoveredApplication == nil else {
                self.hideTask = nil
                return
            }
            self.requestedApplication = nil
            self.loadTask?.cancel()
            self.panelController.hide()
            self.hideTask = nil
        }
    }

    private func isInDockHotZone(_ point: CGPoint) -> Bool {
        dockHotZones.contains { $0.contains(point) }
    }

    private static func makeDockHotZones(orientation: String, depth: CGFloat) -> [CGRect] {
        NSScreen.screens.map { screen in
            switch orientation {
            case "left":
                return CGRect(
                    x: screen.frame.minX,
                    y: screen.frame.minY,
                    width: depth,
                    height: screen.frame.height
                )
            case "right":
                return CGRect(
                    x: screen.frame.maxX - depth,
                    y: screen.frame.minY,
                    width: depth,
                    height: screen.frame.height
                )
            default:
                return CGRect(
                    x: screen.frame.minX,
                    y: screen.frame.minY,
                    width: screen.frame.width,
                    height: depth
                )
            }
        }
    }

    private func show(application: DockApplication) {
        requestedApplication = application
        panelController.model.resetSelection()
        guard CGPreflightScreenCaptureAccess() else {
            AppLog.runtime.error("Screen capture permission missing")
            panelController.model.beginLoading(applicationName: application.name)
            panelController.show(application: application)
            panelController.model.fail(message: "请先在菜单栏开启屏幕录制权限")
            return
        }
        loadTask?.cancel()
        loadTask = Task(priority: .utility) { [weak self] in
            do {
                guard let self else { return }
                let rawDescriptors = await WindowCaptureService.lightweightWindowDescriptors(
                    processIdentifier: application.processIdentifier
                )
                var preferredWindowID = rawDescriptors.flatMap {
                    AccessibilityReader.preferredWindowID(
                        processIdentifier: application.processIdentifier,
                        windows: $0
                    ) ?? $0.first?.id
                }
                let descriptors = rawDescriptors.map {
                    self.windowsInStableOrder(
                        $0,
                        processIdentifier: application.processIdentifier,
                        id: { $0.id }
                    )
                }
                try Task.checkCancellation()
                guard self.requestedApplication == application else { return }

                let now = ProcessInfo.processInfo.systemUptime
                self.removeExpiredCacheEntries(now: now)
                if let descriptors, !descriptors.isEmpty {
                    let cached = descriptors.compactMap {
                        self.cachedPreview(
                            for: $0,
                            processIdentifier: application.processIdentifier,
                            now: now
                        )
                    }
                    if cached.count == descriptors.count {
                        self.panelController.model.present(
                            applicationName: application.name,
                            windows: cached,
                            preferredWindowID: preferredWindowID
                        )
                        self.panelController.show(
                            application: application,
                            windowCount: cached.count
                        )
                        AppLog.runtime.debug(
                            "Metadata cache hit for \(application.name, privacy: .public): windows=\(cached.count)"
                        )
                        return
                    }
                }

                self.panelController.model.beginLoading(applicationName: application.name)
                self.panelController.show(application: application)
                try await Task.sleep(
                    nanoseconds: UInt64(self.loadDelay * 1_000_000_000)
                )
                try Task.checkCancellation()
                guard self.requestedApplication == application else { return }

                let loadStartedAt = ProcessInfo.processInfo.systemUptime
                let captureCandidates = try await WindowCaptureService.windowCandidates(
                    processIdentifier: application.processIdentifier
                )
                if preferredWindowID == nil {
                    let candidateDescriptors = captureCandidates.map {
                        WindowDescriptor(
                            id: $0.preview.id,
                            title: $0.preview.title,
                            frame: $0.preview.frame
                        )
                    }
                    preferredWindowID = AccessibilityReader.preferredWindowID(
                        processIdentifier: application.processIdentifier,
                        windows: candidateDescriptors
                    ) ?? captureCandidates.first?.preview.id
                }
                let orderedCaptureCandidates = self.windowsInStableOrder(
                    captureCandidates,
                    processIdentifier: application.processIdentifier,
                    id: { $0.preview.id }
                )
                try Task.checkCancellation()
                guard self.requestedApplication == application else { return }
                let candidates = orderedCaptureCandidates.map(\.preview)

                let cacheCheckTime = ProcessInfo.processInfo.systemUptime
                self.removeExpiredCacheEntries(now: cacheCheckTime)
                let cached = candidates.compactMap {
                    self.cachedPreview(
                        id: $0.id,
                        title: $0.title,
                        frame: $0.frame,
                        processIdentifier: application.processIdentifier,
                        now: cacheCheckTime
                    )
                }
                if !cached.isEmpty,
                   candidates.map(\.id).starts(with: cached.map(\.id)),
                   preferredWindowID.map({ preferredID in
                       cached.contains { $0.id == preferredID }
                   }) ?? true {
                    self.panelController.model.finish(
                        windows: cached,
                        preferredWindowID: preferredWindowID
                    )
                    self.panelController.resizeAndReposition(
                        application: application,
                        windowCount: cached.count
                    )
                }

                let cachedIDs = Set(cached.map(\.id))
                let uncachedCandidates = orderedCaptureCandidates.filter {
                    !cachedIDs.contains($0.preview.id)
                }
                let captured = try await WindowCaptureService.capturedPreviews(
                    for: uncachedCandidates
                )
                try Task.checkCancellation()
                guard self.requestedApplication == application else { return }

                for preview in captured {
                    self.thumbnailCache[preview.id] = CachedThumbnail(
                        preview: preview,
                        processIdentifier: application.processIdentifier,
                        capturedAt: ProcessInfo.processInfo.systemUptime
                    )
                }
                let previewsByID = Dictionary(
                    uniqueKeysWithValues: (cached + captured).map { ($0.id, $0) }
                )
                let windows = candidates.compactMap { previewsByID[$0.id] }
                let elapsedMilliseconds = Int(
                    (ProcessInfo.processInfo.systemUptime - loadStartedAt) * 1_000
                )
                AppLog.runtime.info(
                    "Preview load for \(application.name, privacy: .public): candidates=\(candidates.count) valid=\(windows.count) captured=\(captured.count) elapsedMs=\(elapsedMilliseconds)"
                )
                self.panelController.model.finish(
                    windows: windows,
                    preferredWindowID: preferredWindowID
                )
                self.panelController.resizeAndReposition(
                    application: application,
                    windowCount: windows.count
                )
            } catch is CancellationError {
                return
            } catch {
                AppLog.runtime.error(
                    "Preview loading failed: \(error.localizedDescription, privacy: .public)"
                )
                guard self?.requestedApplication == application else { return }
                self?.panelController.model.fail(message: "无法读取窗口缩略图")
            }
        }
    }

    private func quitRequestedApplication() {
        guard let application = requestedApplication,
              let runningApplication = NSRunningApplication(
                processIdentifier: application.processIdentifier
              ) else {
            panelController.hide()
            return
        }

        loadTask?.cancel()
        if runningApplication.terminate() {
            requestedApplication = nil
            hoveredApplication = nil
            panelController.hide()
        } else {
            panelController.model.fail(message: "应用拒绝退出请求")
        }
    }

    private func cachedPreview(
        for descriptor: WindowDescriptor,
        processIdentifier: pid_t,
        now: TimeInterval
    ) -> WindowPreview? {
        cachedPreview(
            id: descriptor.id,
            title: descriptor.title,
            frame: descriptor.frame,
            processIdentifier: processIdentifier,
            now: now
        )
    }

    private func cachedPreview(
        id: CGWindowID,
        title: String,
        frame: CGRect,
        processIdentifier: pid_t,
        now: TimeInterval
    ) -> WindowPreview? {
        guard let cached = thumbnailCache[id],
              cached.processIdentifier == processIdentifier,
              now - cached.capturedAt <= cacheLifetime,
              cached.preview.title == title,
              WindowSelection.framesMatch(cached.preview.frame, frame) else {
            return nil
        }
        return cached.preview
    }

    private func removeExpiredCacheEntries(now: TimeInterval) {
        thumbnailCache = thumbnailCache.filter {
            now - $0.value.capturedAt <= cacheLifetime
        }
    }

    private func windowsInStableOrder<Element>(
        _ windows: [Element],
        processIdentifier: pid_t,
        id: (Element) -> CGWindowID
    ) -> [Element] {
        let currentIDs = windows.map(id)
        let stableIDs = WindowOrdering.preservingExistingOrder(
            current: currentIDs,
            previous: windowOrderByProcess[processIdentifier] ?? []
        )
        windowOrderByProcess[processIdentifier] = stableIDs
        let windowsByID = Dictionary(
            uniqueKeysWithValues: windows.map { (id($0), $0) }
        )
        return stableIDs.compactMap { windowsByID[$0] }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private var permissionStatusItem: NSMenuItem?
    private var panelController: PanelController?
    private var coordinator: DockHoverCoordinator?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        installStatusItem()

        let panelController = PanelController()
        let coordinator = DockHoverCoordinator(panelController: panelController)
        self.panelController = panelController
        self.coordinator = coordinator
        coordinator.start()

        let accessibilityGranted = AccessibilityReader.requestAccess()
        let screenCaptureGranted = CGPreflightScreenCaptureAccess()
        AppLog.runtime.info(
            "Permission state accessibility=\(accessibilityGranted) screenCapture=\(screenCaptureGranted)"
        )
        refreshPermissionStatus()
        if accessibilityGranted {
            if !screenCaptureGranted {
                _ = WindowCaptureService.requestAccess()
            }
        } else {
            DispatchQueue.main.async { [weak self] in
                self?.showAccessibilityRequiredAlert()
            }
        }
    }

    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "rectangle.stack", accessibilityDescription: "窗口悬浮预览")

        let menu = NSMenu()
        menu.delegate = self
        let status = NSMenuItem(title: "状态：正在检查权限", action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)
        permissionStatusItem = status
        menu.addItem(.separator())
        let permissionItem = NSMenuItem(
            title: "重新检查权限",
            action: #selector(requestPermissions),
            keyEquivalent: ""
        )
        permissionItem.target = self
        menu.addItem(permissionItem)
        let accessibilityItem = NSMenuItem(
            title: "打开辅助功能设置",
            action: #selector(openAccessibilitySettings),
            keyEquivalent: ""
        )
        accessibilityItem.target = self
        menu.addItem(accessibilityItem)
        let screenCaptureItem = NSMenuItem(
            title: "打开屏幕录制设置",
            action: #selector(openScreenCaptureSettings),
            keyEquivalent: ""
        )
        screenCaptureItem.target = self
        menu.addItem(screenCaptureItem)
        menu.addItem(.separator())
        let quitItem = NSMenuItem(title: "退出", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
        item.menu = menu
        statusItem = item
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshPermissionStatus()
    }

    @objc private func requestPermissions() {
        if !AXIsProcessTrusted() {
            _ = AccessibilityReader.requestAccess()
            showAccessibilityRequiredAlert()
        } else if !CGPreflightScreenCaptureAccess() {
            _ = WindowCaptureService.requestAccess()
        } else {
            let alert = NSAlert()
            alert.messageText = "权限已就绪"
            alert.informativeText = "现在把鼠标停在 Dock 中正在运行的应用图标上即可。"
            alert.runModal()
        }
        refreshPermissionStatus()
    }

    private func refreshPermissionStatus() {
        let accessibilityGranted = AXIsProcessTrusted()
        let screenCaptureGranted = CGPreflightScreenCaptureAccess()
        let symbolName: String
        if !accessibilityGranted {
            permissionStatusItem?.title = "状态：需要辅助功能权限"
            symbolName = "exclamationmark.triangle.fill"
        } else if !screenCaptureGranted {
            permissionStatusItem?.title = "状态：需要屏幕录制权限"
            symbolName = "exclamationmark.triangle.fill"
        } else {
            permissionStatusItem?.title = "状态：已就绪"
            symbolName = "rectangle.stack"
        }
        let image = NSImage(
            systemSymbolName: symbolName,
            accessibilityDescription: permissionStatusItem?.title
        )
        image?.isTemplate = true
        statusItem?.button?.image = image
    }

    private func showAccessibilityRequiredAlert() {
        guard !AXIsProcessTrusted() else {
            refreshPermissionStatus()
            return
        }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "需要开启辅助功能权限"
        alert.informativeText = "没有此权限，应用无法识别 Dock 图标，因此悬停不会有任何响应。开启后无需重新安装。"
        alert.addButton(withTitle: "打开系统设置")
        alert.addButton(withTitle: "稍后")
        NSRunningApplication.current.activate(options: [])
        if alert.runModal() == .alertFirstButtonReturn {
            openAccessibilitySettings()
        }
    }

    @objc private func openAccessibilitySettings() {
        openSystemSettings(anchor: "Privacy_Accessibility")
    }

    @objc private func openScreenCaptureSettings() {
        openSystemSettings(anchor: "Privacy_ScreenCapture")
    }

    private func openSystemSettings(anchor: String) {
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)"
        ) else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

@main
enum DockWindowPreviewApp {
    static func main() {
        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.delegate = delegate
        application.run()
    }
}
