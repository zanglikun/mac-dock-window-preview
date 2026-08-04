#!/usr/bin/env swift

import AppKit
import Foundation

let canvasSize = 1024
let outputURL = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "Resources/AppIcon.png")

func color(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: red / 255, green: green / 255, blue: blue / 255, alpha: alpha)
}

func roundedGradient(
    _ rect: NSRect,
    radius: CGFloat,
    colors: [NSColor],
    angle: CGFloat,
    shadow: NSShadow? = nil,
    stroke: NSColor? = nil,
    lineWidth: CGFloat = 0
) {
    let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    NSGraphicsContext.current?.saveGraphicsState()
    shadow?.set()
    NSGradient(colors: colors)?.draw(in: path, angle: angle)
    NSGraphicsContext.current?.restoreGraphicsState()
    if let stroke {
        stroke.setStroke()
        path.lineWidth = lineWidth
        path.stroke()
    }
}

func drawWindow(_ rect: NSRect, colors: [NSColor], emphasized: Bool = false) {
    let shadow = NSShadow()
    shadow.shadowColor = color(5, 10, 35, emphasized ? 0.42 : 0.28)
    shadow.shadowBlurRadius = emphasized ? 30 : 20
    shadow.shadowOffset = NSSize(width: 0, height: -10)
    roundedGradient(
        rect,
        radius: 42,
        colors: colors,
        angle: -65,
        shadow: shadow,
        stroke: color(225, 246, 255, emphasized ? 0.70 : 0.42),
        lineWidth: emphasized ? 6 : 4
    )

    let titleBar = NSBezierPath()
    titleBar.move(to: NSPoint(x: rect.minX + 28, y: rect.maxY - 58))
    titleBar.line(to: NSPoint(x: rect.maxX - 28, y: rect.maxY - 58))
    titleBar.lineWidth = 4
    color(225, 246, 255, 0.30).setStroke()
    titleBar.stroke()

    let dotY = rect.maxY - 31
    for (index, dotColor) in [color(255, 105, 112), color(255, 196, 76), color(92, 222, 154)].enumerated() {
        dotColor.setFill()
        NSBezierPath(ovalIn: NSRect(x: rect.minX + 28 + CGFloat(index) * 24, y: dotY - 7, width: 14, height: 14)).fill()
    }

    color(230, 247, 255, emphasized ? 0.16 : 0.10).setFill()
    NSBezierPath(roundedRect: NSRect(x: rect.minX + 34, y: rect.minY + 42, width: rect.width * 0.52, height: rect.height * 0.36), xRadius: 18, yRadius: 18).fill()
}

guard let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: canvasSize,
    pixelsHigh: canvasSize,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
) else {
    fatalError("Unable to create bitmap")
}
bitmap.size = NSSize(width: canvasSize, height: canvasSize)

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
NSGraphicsContext.current?.shouldAntialias = true
NSColor.clear.setFill()
NSRect(x: 0, y: 0, width: canvasSize, height: canvasSize).fill()

let iconRect = NSRect(x: 76, y: 76, width: 872, height: 872)
let iconShadow = NSShadow()
iconShadow.shadowColor = color(14, 22, 62, 0.42)
iconShadow.shadowBlurRadius = 42
iconShadow.shadowOffset = NSSize(width: 0, height: -18)
roundedGradient(
    iconRect,
    radius: 205,
    colors: [color(15, 29, 76), color(28, 55, 137), color(63, 45, 142)],
    angle: -52,
    shadow: iconShadow,
    stroke: color(186, 222, 255, 0.28),
    lineWidth: 5
)

let glow = NSGradient(colorsAndLocations:
    (color(80, 220, 255, 0.25), 0),
    (color(127, 92, 255, 0.07), 0.55),
    (color(127, 92, 255, 0), 1)
)
glow?.draw(in: NSBezierPath(ovalIn: NSRect(x: 190, y: 300, width: 650, height: 650)), relativeCenterPosition: .zero)

drawWindow(
    NSRect(x: 202, y: 388, width: 352, height: 286),
    colors: [color(79, 83, 210, 0.90), color(35, 67, 158, 0.94)]
)
drawWindow(
    NSRect(x: 474, y: 370, width: 344, height: 282),
    colors: [color(32, 177, 218, 0.84), color(43, 84, 189, 0.94)]
)
drawWindow(
    NSRect(x: 314, y: 480, width: 400, height: 326),
    colors: [color(83, 210, 244, 0.88), color(86, 67, 214, 0.96)],
    emphasized: true
)

let hoverArc = NSBezierPath()
hoverArc.move(to: NSPoint(x: 292, y: 392))
hoverArc.curve(
    to: NSPoint(x: 732, y: 392),
    controlPoint1: NSPoint(x: 372, y: 502),
    controlPoint2: NSPoint(x: 652, y: 502)
)
hoverArc.lineWidth = 12
hoverArc.lineCapStyle = .round
color(99, 226, 255, 0.82).setStroke()
hoverArc.stroke()

let dockShadow = NSShadow()
dockShadow.shadowColor = color(4, 10, 31, 0.52)
dockShadow.shadowBlurRadius = 28
dockShadow.shadowOffset = NSSize(width: 0, height: -12)
roundedGradient(
    NSRect(x: 176, y: 178, width: 672, height: 178),
    radius: 54,
    colors: [color(63, 85, 139, 0.96), color(26, 40, 83, 0.98)],
    angle: -90,
    shadow: dockShadow,
    stroke: color(192, 225, 255, 0.32),
    lineWidth: 5
)

let tileRects = [
    NSRect(x: 272, y: 217, width: 102, height: 102),
    NSRect(x: 461, y: 207, width: 122, height: 122),
    NSRect(x: 650, y: 217, width: 102, height: 102)
]
let tileColors = [
    [color(52, 203, 235), color(44, 90, 213)],
    [color(115, 229, 255), color(89, 65, 223)],
    [color(255, 127, 119), color(209, 67, 151)]
]
for index in tileRects.indices {
    let tileShadow = NSShadow()
    tileShadow.shadowColor = index == 1 ? color(94, 220, 255, 0.75) : color(3, 8, 27, 0.35)
    tileShadow.shadowBlurRadius = index == 1 ? 28 : 12
    tileShadow.shadowOffset = .zero
    roundedGradient(
        tileRects[index],
        radius: index == 1 ? 32 : 27,
        colors: tileColors[index],
        angle: -55,
        shadow: tileShadow,
        stroke: color(234, 250, 255, 0.55),
        lineWidth: 4
    )
}

color(236, 250, 255, 0.86).setStroke()
for offset in [CGFloat(0), 20, 40] {
    let miniWindow = NSBezierPath(roundedRect: NSRect(x: 491 + offset, y: 242 + offset * 0.22, width: 52, height: 42), xRadius: 11, yRadius: 11)
    miniWindow.lineWidth = 5
    miniWindow.stroke()
}

let focusShadow = NSShadow()
focusShadow.shadowColor = color(255, 111, 105, 0.85)
focusShadow.shadowBlurRadius = 24
focusShadow.shadowOffset = .zero
NSGraphicsContext.current?.saveGraphicsState()
focusShadow.set()
color(255, 112, 105).setFill()
NSBezierPath(ovalIn: NSRect(x: 489, y: 348, width: 46, height: 46)).fill()
NSGraphicsContext.current?.restoreGraphicsState()

NSGraphicsContext.restoreGraphicsState()

guard let png = bitmap.representation(using: .png, properties: [:]) else {
    fatalError("Unable to encode PNG")
}
try FileManager.default.createDirectory(
    at: outputURL.deletingLastPathComponent(),
    withIntermediateDirectories: true
)
try png.write(to: outputURL)
print(outputURL.path)
