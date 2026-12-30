import CoreGraphics
import Foundation

struct WindowSignature {
    let title: String
    let frame: CGRect

    func match(in candidates: [WindowSignature]) -> Int? {
        let matchingFrames = candidates.indices.filter { WindowSelection.framesMatch(frame, candidates[$0].frame) }
        let exact = matchingFrames.filter { candidates[$0].title == title }
        if !exact.isEmpty { return exact.count == 1 ? exact[0] : nil }
        let decorated = matchingFrames.filter { index in
            let other = candidates[index].title
            return [" - ", " — ", " – "].contains { separator in
                other.hasPrefix(title + separator) || title.hasPrefix(other + separator)
            }
        }
        return decorated.count == 1 ? decorated[0] : nil
    }
}

enum WindowSelection {
    static func isEligible(
        title: String?,
        frame: CGRect,
        alpha: Double
    ) -> Bool {
        normalizedTitle(title) != nil
            && alpha >= 0.05
            && frame.width >= 120
            && frame.height >= 80
    }

    static func framesMatch(_ lhs: CGRect, _ rhs: CGRect, tolerance: CGFloat = 12) -> Bool {
        abs(lhs.minX - rhs.minX) <= tolerance
            && abs(lhs.minY - rhs.minY) <= tolerance
            && abs(lhs.width - rhs.width) <= tolerance
            && abs(lhs.height - rhs.height) <= tolerance
    }

    static func normalizedTitle(_ title: String?) -> String? {
        guard let title else { return nil }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

enum WindowOrdering {
    static func preservingExistingOrder<ID: Hashable>(
        current: [ID],
        previous: [ID]
    ) -> [ID] {
        let currentIDs = Set(current)
        let retained = previous.filter { currentIDs.contains($0) }
        let retainedIDs = Set(retained)
        return retained + current.filter { !retainedIDs.contains($0) }
    }

    static func adjacentID<ID: Equatable>(
        in ids: [ID],
        current: ID?,
        reverse: Bool
    ) -> ID? {
        guard !ids.isEmpty else { return nil }
        guard let current, let index = ids.firstIndex(of: current) else {
            return reverse ? ids.last : ids.first
        }
        let offset = reverse ? ids.count - 1 : 1
        return ids[(index + offset) % ids.count]
    }
}

enum ThumbnailQuality {
    static func isUseful(_ image: CGImage) -> Bool {
        let width = 16
        let height = 12
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return false
        }
        context.interpolationQuality = .low
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        var visibleSamples = 0
        var luminanceSum = 0.0
        var luminanceSquaredSum = 0.0
        for offset in stride(from: 0, to: pixels.count, by: 4) {
            let alpha = Double(pixels[offset + 3]) / 255
            guard alpha >= 0.08 else { continue }
            let red = Double(pixels[offset]) / 255
            let green = Double(pixels[offset + 1]) / 255
            let blue = Double(pixels[offset + 2]) / 255
            let luminance = red * 0.2126 + green * 0.7152 + blue * 0.0722
            visibleSamples += 1
            luminanceSum += luminance
            luminanceSquaredSum += luminance * luminance
        }

        guard visibleSamples >= width * height / 5 else { return false }
        let mean = luminanceSum / Double(visibleSamples)
        let variance = max(0, luminanceSquaredSum / Double(visibleSamples) - mean * mean)
        let isNearWhiteAndUniform = mean >= 0.96 && variance <= 0.0005
        let isNearBlackAndUniform = mean <= 0.015 && variance <= 0.0002
        return !isNearWhiteAndUniform && !isNearBlackAndUniform
    }
}
