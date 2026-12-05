import AppKit
import Foundation

guard CommandLine.arguments.count == 2 else {
    fatalError("Usage: swift generate-app-icon.swift <output.icns>")
}

let outputURL = URL(fileURLWithPath: CommandLine.arguments[1])
let fileManager = FileManager.default
try fileManager.createDirectory(
    at: outputURL.deletingLastPathComponent(),
    withIntermediateDirectories: true
)

let temporaryDirectory = fileManager.temporaryDirectory
    .appendingPathComponent("sub2api-icon-\(UUID().uuidString)", isDirectory: true)
let iconsetURL = temporaryDirectory.appendingPathComponent("AppIcon.iconset", isDirectory: true)
let masterURL = temporaryDirectory.appendingPathComponent("AppIcon-1024.png")
try fileManager.createDirectory(at: iconsetURL, withIntermediateDirectories: true)
defer { try? fileManager.removeItem(at: temporaryDirectory) }

let canvasSize = 1024
let bitmap = NSBitmapImageRep(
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
)!

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
NSGraphicsContext.current?.imageInterpolation = .high

let canvas = NSRect(x: 0, y: 0, width: canvasSize, height: canvasSize)
let iconShape = NSBezierPath(roundedRect: canvas.insetBy(dx: 12, dy: 12), xRadius: 220, yRadius: 220)
NSGradient(colors: [
    NSColor(calibratedWhite: 0.19, alpha: 1),
    NSColor(calibratedWhite: 0.075, alpha: 1),
    NSColor(calibratedWhite: 0.025, alpha: 1)
])!.draw(in: iconShape, angle: 135)

NSGraphicsContext.current?.saveGraphicsState()
iconShape.addClip()
let glow = NSGradient(colors: [
    NSColor(calibratedWhite: 0.72, alpha: 0.10),
    NSColor(calibratedWhite: 0.72, alpha: 0.035),
    NSColor(calibratedWhite: 0.72, alpha: 0)
])!
glow.draw(in: NSRect(x: 170, y: 520, width: 700, height: 560), relativeCenterPosition: NSPoint(x: -0.32, y: -0.28))
NSGraphicsContext.current?.restoreGraphicsState()

let tileBorder = NSBezierPath(roundedRect: canvas.insetBy(dx: 18, dy: 18), xRadius: 214, yRadius: 214)
tileBorder.lineWidth = 2
NSColor(calibratedWhite: 1, alpha: 0.12).setStroke()
tileBorder.stroke()

let center = NSPoint(x: 512, y: 512)
let radius: CGFloat = 272
let hexagon = NSBezierPath()
for index in 0..<6 {
    let angle = CGFloat(index) * .pi / 3 - .pi / 6
    let point = NSPoint(
        x: center.x + cos(angle) * radius,
        y: center.y + sin(angle) * radius
    )
    if index == 0 { hexagon.move(to: point) } else { hexagon.line(to: point) }
}
hexagon.close()
hexagon.lineJoinStyle = .round
hexagon.lineWidth = 32

NSGraphicsContext.current?.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = NSColor(calibratedWhite: 0, alpha: 0.58)
shadow.shadowBlurRadius = 34
shadow.shadowOffset = NSSize(width: 0, height: -14)
shadow.set()
NSColor(calibratedWhite: 1, alpha: 0.025).setFill()
hexagon.fill()
NSGraphicsContext.current?.restoreGraphicsState()

NSColor(calibratedWhite: 1, alpha: 0.76).setStroke()
hexagon.stroke()

let pulse = NSBezierPath()
pulse.move(to: NSPoint(x: 306, y: 512))
pulse.line(to: NSPoint(x: 418, y: 512))
pulse.line(to: NSPoint(x: 464, y: 512))
pulse.line(to: NSPoint(x: 508, y: 402))
pulse.line(to: NSPoint(x: 558, y: 620))
pulse.line(to: NSPoint(x: 604, y: 466))
pulse.line(to: NSPoint(x: 632, y: 512))
pulse.line(to: NSPoint(x: 718, y: 512))
pulse.lineCapStyle = .round
pulse.lineJoinStyle = .round
pulse.lineWidth = 38

NSGraphicsContext.current?.saveGraphicsState()
let pulseShadow = NSShadow()
pulseShadow.shadowColor = NSColor(calibratedWhite: 1, alpha: 0.24)
pulseShadow.shadowBlurRadius = 18
pulseShadow.shadowOffset = NSSize(width: 0, height: 0)
pulseShadow.set()
NSColor(calibratedWhite: 0.98, alpha: 1).setStroke()
pulse.stroke()
NSGraphicsContext.current?.restoreGraphicsState()

NSGraphicsContext.restoreGraphicsState()

let pngData = bitmap.representation(using: .png, properties: [:])!
try pngData.write(to: masterURL)

let iconSizes: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (filename, size) in iconSizes {
    let destination = iconsetURL.appendingPathComponent(filename)
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/sips")
    process.arguments = [
        "-s", "format", "png",
        "-z", String(size), String(size),
        masterURL.path,
        "--out", destination.path
    ]
    try process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
        fatalError("Failed to render \(filename)")
    }
}

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", "-o", outputURL.path, iconsetURL.path]
try iconutil.run()
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else {
    fatalError("Failed to assemble AppIcon.icns")
}

print("Created \(outputURL.path)")
