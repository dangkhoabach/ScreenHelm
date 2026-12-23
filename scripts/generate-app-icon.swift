// Renders the app icon set from code, so the project needs no design tool to produce
// ScreenHelmApp/Resources/Assets.xcassets/AppIcon.appiconset.
//
// The icon is a rounded square in the app's colour with two layers on it: behind, see-through, a display on its stand;
// in front, solid, the helm that steers it. All of the author's apps are built this way.
//
// Run once (or whenever the look changes):
//   swift scripts/generate-app-icon.swift
import AppKit

let root = URL(fileURLWithPath: CommandLine.arguments.first!).deletingLastPathComponent().deletingLastPathComponent()
let iconset = root.appendingPathComponent("ScreenHelmApp/Resources/Assets.xcassets/AppIcon.appiconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

let tileTop: UInt32 = 0xFB8B3C, tileBottom: UInt32 = 0xC2410C, ink: UInt32 = 0xFFFFFF
/// A light glyph on a deep tile, or a dark glyph on a bright one. The layer behind and the shadow follow from it.
let inkIsLight = true

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

/// A rectangle with round corners.
func bar(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerWidth: radius, cornerHeight: radius, transform: nil)
}

/// A stroked line through `points`, with round ends and corners.
func line(_ c: CGContext, _ points: [CGPoint], _ width: CGFloat) {
    c.setLineWidth(width); c.setLineCap(.round); c.setLineJoin(.round)
    c.addLines(between: points); c.strokePath()
}

/// A gradient from the top of the tile to its bottom. Each stop is a place between 0 and 1 and a colour.
func shade(_ c: CGContext, _ stops: [(CGFloat, CGColor)]) {
    let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: stops.map { $0.1 } as CFArray, locations: stops.map { $0.0 })!
    c.drawLinearGradient(gradient, start: p(0, 100), end: p(0, 924), options: [])
}

/// The layer behind: a display on its stand.
func drawBack(_ c: CGContext) {
    c.addPath(bar(232, 250, 560, 400, 62)); c.addRect(CGRect(x: 482, y: 650, width: 60, height: 72)); c.addPath(bar(392, 716, 240, 50, 25))
    c.fillPath()
}

/// The layer in front: the helm that steers it.
func drawFront(_ c: CGContext) {
    c.setLineWidth(44); c.strokeEllipse(in: CGRect(x: 412, y: 350, width: 200, height: 200))
    for degrees in [0.0, 60.0, 120.0] {
        let dx = CGFloat(cos(degrees * .pi / 180)) * 166, dy = CGFloat(sin(degrees * .pi / 180)) * 166
        line(c, [p(512 - dx, 450 - dy), p(512 + dx, 450 + dy)], 34)
    }
    c.fillEllipse(in: CGRect(x: 478, y: 416, width: 68, height: 68))
}

/// Drawn on a 1024-point canvas with y pointing down; every size is scaled down from it.
/// A shadow is measured in pixels, not in points of the canvas, so it takes `scale`.
func drawIcon(_ c: CGContext, scale: CGFloat) {
    // macOS icon grid: the rounded square occupies about 80% of the canvas.
    let tile = bar(100, 100, 824, 824, 185)
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -22 * scale), blur: 40 * scale, color: color(0x000000, 0.3))
    c.addPath(tile); c.setFillColor(color(tileBottom)); c.fillPath()
    c.restoreGState()

    c.saveGState()
    c.addPath(tile); c.clip()
    shade(c, [(0, color(tileTop)), (1, color(tileBottom))])
    shade(c, [(0, color(0xFFFFFF, 0.26)), (0.5, color(0xFFFFFF, 0)), (1, color(0xFFFFFF, 0))])
    c.restoreGState()

    // A light rim at the top edge and a dark one at the bottom.
    c.saveGState()
    c.addPath(bar(102, 102, 820, 820, 183)); c.setLineWidth(4); c.replacePathWithStrokedPath(); c.clip()
    shade(c, [(0, color(0xFFFFFF, 0.6)), (0.35, color(0xFFFFFF, 0)), (1, color(0x000000, 0.16))])
    c.restoreGState()

    c.saveGState()
    c.setAlpha(inkIsLight ? 0.4 : 0.24)
    c.beginTransparencyLayer(auxiliaryInfo: nil)
    c.setFillColor(color(ink)); c.setStrokeColor(color(ink))
    drawBack(c)
    c.endTransparencyLayer()
    c.restoreGState()

    c.saveGState()
    if inkIsLight {
        c.setShadow(offset: CGSize(width: 0, height: -10 * scale), blur: 24 * scale, color: color(tileBottom, 0.55))
    } else {
        c.setShadow(offset: CGSize(width: 0, height: -6 * scale), blur: 16 * scale, color: color(0xFFFFFF, 0.35))
    }
    c.beginTransparencyLayer(auxiliaryInfo: nil)
    c.setFillColor(color(ink)); c.setStrokeColor(color(ink))
    drawFront(c)
    c.endTransparencyLayer()
    c.restoreGState()
}

// Contents.json already lists these file names, so only the pictures are written.
for (points, scale) in [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)] {
    let pixels = points * scale
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let context = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
    context.interpolationQuality = .high
    // The canvas is 1024 points with y pointing down, as the numbers above are written.
    let factor = CGFloat(pixels) / 1024
    context.translateBy(x: 0, y: CGFloat(pixels))
    context.scaleBy(x: factor, y: -factor)
    drawIcon(context, scale: factor)
    let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
    try rep.representation(using: .png, properties: [:])!.write(to: iconset.appendingPathComponent(name))
}
print("Wrote 10 icons to \(iconset.path)")
