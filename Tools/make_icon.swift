import AppKit
import Foundation

// Usage: swift Tools/make_icon.swift <out dir>  → <out dir>/AppIcon.icns
// Octatrack-family look: light tile, black knob with an LED dot, "SYX" over five MIDI socket pins.
let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "build"
let iconset = "\(outDir)/AppIcon.iconset"
try? FileManager.default.createDirectory(atPath: iconset, withIntermediateDirectories: true)

/// Fills a circle of radius `r` (fraction of the icon size) at (x, y), also fractions, y measured from the top.
func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ size: CGFloat) {
    NSBezierPath(ovalIn: NSRect(x: (x - r) * size, y: (1 - y - r) * size, width: 2 * r * size, height: 2 * r * size)).fill()
}

/// Draws the icon into a bitmap of exactly `size` pixels, so Retina screens don't double it.
func render(_ size: CGFloat) -> NSBitmapImageRep {
    let px = Int(size)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let tile = NSRect(x: 0, y: 0, width: size, height: size).insetBy(dx: size * 0.04, dy: size * 0.04)
    NSColor(calibratedWhite: 0.94, alpha: 1).setFill()
    NSBezierPath(roundedRect: tile, xRadius: size * 0.22, yRadius: size * 0.22).fill()
    NSColor(calibratedWhite: 0.08, alpha: 1).setFill()
    dot(0.5, 0.5, 0.293, size)
    NSColor.white.setFill()
    dot(0.693, 0.293, 0.027, size)
    for (x, y) in [(0.353, 0.48), (0.647, 0.48), (0.387, 0.6), (0.613, 0.6), (0.5, 0.64)] {
        dot(CGFloat(x), CGFloat(y), 0.033, size)
    }
    let font = NSFont.systemFont(ofSize: size * 0.1, weight: .bold)
    let label = NSAttributedString(string: "SYX", attributes: [.font: font, .foregroundColor: NSColor.white])
    let w = label.size().width
    label.draw(at: NSPoint(x: (size - w) / 2, y: size * (1 - 0.427) - font.capHeight / 2 - size * 0.012))
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

for (name, px) in [("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64), ("128x128", 128), ("128x128@2x", 256), ("256x256", 256), ("256x256@2x", 512), ("512x512", 512), ("512x512@2x", 1024)] {
    guard let png = render(CGFloat(px)).representation(using: .png, properties: [:]) else { continue }
    try? png.write(to: URL(fileURLWithPath: "\(iconset)/icon_\(name).png"))
}
let task = Process()
task.launchPath = "/usr/bin/iconutil"
task.arguments = ["-c", "icns", iconset, "-o", "\(outDir)/AppIcon.icns"]
task.launch(); task.waitUntilExit()
try? FileManager.default.removeItem(atPath: iconset)
print("wrote \(outDir)/AppIcon.icns")
