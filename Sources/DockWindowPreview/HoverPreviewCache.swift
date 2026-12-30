import Foundation

@MainActor
struct HoverPreviewCache {
    struct Snapshot {
        let windows: [WindowPreview]
        let preferredID: WindowPreview.ID?
    }

    private struct Entry {
        let application: DockApplication
        let snapshot: Snapshot
        let recordedAt: TimeInterval
    }

    private var entries: [pid_t: Entry] = [:]

    mutating func store(_ windows: [WindowPreview], preferredID: WindowPreview.ID?, for application: DockApplication,
                        now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        let pid = application.processIdentifier
        if entries[pid] == nil, entries.count >= 8,
           let oldest = entries.min(by: { $0.value.recordedAt < $1.value.recordedAt }) {
            entries.removeValue(forKey: oldest.key)
        }
        entries[pid] = Entry(application: application, snapshot: Snapshot(windows: windows, preferredID: preferredID), recordedAt: now)
    }

    mutating func didActivate(_ window: WindowPreview, for application: DockApplication) {
        let pid = application.processIdentifier
        guard let entry = entries[pid], entry.application == application else { return }
        let windows = entry.snapshot.windows.map { card in
            guard card.id == window.id, card.isMinimized else { return card }
            return WindowPreview(id: card.id, title: card.title, isMinimized: false, image: nil)
        }
        entries[pid] = Entry(application: application, snapshot: Snapshot(windows: windows, preferredID: window.id), recordedAt: entry.recordedAt)
    }

    mutating func discard(pid: pid_t) {
        entries.removeValue(forKey: pid)
    }

    mutating func visit(_ application: DockApplication, now: TimeInterval = ProcessInfo.processInfo.systemUptime,
                        showCached: (Snapshot) -> Void,
                        refresh: @escaping @MainActor () async -> Void) -> Task<Void, Never> {
        entries = entries.filter { now - $0.value.recordedAt < 30 }
        let cached = entries[application.processIdentifier].flatMap { $0.application == application ? $0.snapshot : nil }
        if let cached { showCached(cached) }
        let shouldWait = cached != nil
        return Task(priority: .utility) {
            if shouldWait {
                do { try await Task.sleep(for: .seconds(2)) } catch { return }
            }
            guard !Task.isCancelled else { return }
            await refresh()
        }
    }
}
