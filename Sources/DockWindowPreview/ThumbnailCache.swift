import AppKit

struct ThumbnailCache {
    private struct Entry {
        let descriptor: WindowDescriptor
        let image: NSImage?
        let pid: pid_t
        let expiresAt: TimeInterval
    }

    private var entries: [CGWindowID: Entry] = [:]

    mutating func store(_ image: NSImage?, for descriptor: WindowDescriptor, pid: pid_t, now: TimeInterval) {
        let lifetime: TimeInterval = image == nil ? 4 : 30
        entries[descriptor.id] = Entry(descriptor: descriptor, image: image, pid: pid, expiresAt: now + lifetime)
    }

    mutating func lookup(_ descriptors: [WindowDescriptor], pid: pid_t, now: TimeInterval) -> (images: [CGWindowID: NSImage], missing: [WindowDescriptor]) {
        entries = entries.filter { $0.value.expiresAt > now }
        var images: [CGWindowID: NSImage] = [:]
        var missing: [WindowDescriptor] = []
        for descriptor in descriptors {
            if let entry = entries[descriptor.id], entry.pid == pid,
               entry.descriptor.title == descriptor.title,
               WindowSelection.framesMatch(entry.descriptor.frame, descriptor.frame) {
                images[descriptor.id] = entry.image
            } else {
                missing.append(descriptor)
            }
        }
        return (images, missing)
    }

    mutating func discard(pid: pid_t) {
        entries = entries.filter { $0.value.pid != pid }
    }
}
