// Renders the BluePair app icon (1024x1024 PNG). Usage: swift make-icon.swift out.png
import AppKit

let S: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png"

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(S), pixelsHigh: Int(S),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

// macOS icon grid: 824pt body centered, ~185pt corner radius, soft drop shadow.
let body = NSRect(x: 100, y: 100, width: 824, height: 824)
let shape = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)

ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: NSColor.black.withAlphaComponent(0.35).cgColor)
NSColor(calibratedRed: 0.13, green: 0.36, blue: 0.98, alpha: 1).setFill()
shape.fill()
ctx.restoreGState()

// Background gradient: sky blue -> deep blue.
NSGraphicsContext.saveGraphicsState()
shape.addClip()
NSGradient(colors: [
    NSColor(calibratedRed: 0.36, green: 0.74, blue: 1.00, alpha: 1),
    NSColor(calibratedRed: 0.16, green: 0.42, blue: 0.99, alpha: 1),
    NSColor(calibratedRed: 0.27, green: 0.20, blue: 0.86, alpha: 1),
])!.draw(in: body, angle: -60)

// Soft glossy highlight at the top.
let glow = NSGradient(colors: [NSColor.white.withAlphaComponent(0.28), NSColor.white.withAlphaComponent(0)])!
glow.draw(fromCenter: NSPoint(x: 380, y: 860), radius: 0, toCenter: NSPoint(x: 380, y: 860), radius: 620, options: [])
NSGraphicsContext.restoreGraphicsState()

// White SF Symbol, with subtle shadow.
func symbol(_ name: String, pointSize: CGFloat, weight: NSFont.Weight, center: NSPoint, alpha: CGFloat) {
    let cfg = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
        .applying(.init(paletteColors: [NSColor.white.withAlphaComponent(alpha)]))
    guard let img = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(cfg) else {
        fatalError("missing symbol \(name)")
    }
    let r = NSRect(x: center.x - img.size.width / 2, y: center.y - img.size.height / 2,
                   width: img.size.width, height: img.size.height)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: NSColor(calibratedRed: 0.05, green: 0.1, blue: 0.4, alpha: 0.45).cgColor)
    img.draw(in: r)
    ctx.restoreGState()
}

symbol("computermouse.fill", pointSize: 360, weight: .regular, center: NSPoint(x: 450, y: 470), alpha: 1)
symbol("wave.3.right", pointSize: 190, weight: .semibold, center: NSPoint(x: 700, y: 650), alpha: 0.92)

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
