import AppKit
import CoreGraphics

// Draws the app icon (the owner's pick 11, 7 Dec 2026): a diving mask — a white hand-drawn line on flat ocean
// blue #0B4F9E. 24-point grid, one 1.9 stroke, round ends, no fill, opaque (TestFlight refuses transparency).
// The app icon is hand-drawn because Apple's licence does not allow SF Symbols in app icons; every icon INSIDE
// the app is an SF Symbol.
// Run from the repo:  swift Tools/make-icon.swift
let blue = CGColor(red: 0x0B / 255.0, green: 0x4F / 255.0, blue: 0x9E / 255.0, alpha: 1)
func mask(_ ctx: CGContext) {
    // Drawn on an 84 grid first (the picture he chose from), brought to the 24 grid here.
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: (x - 42) * 0.3 + 12, y: (y - 43) * 0.3 + 12) }
    let p = CGMutablePath()
    p.move(to: pt(18, 32)); p.addLine(to: pt(66, 32))
    p.addQuadCurve(to: pt(70, 37), control: pt(70, 32)); p.addLine(to: pt(70, 46))
    p.addQuadCurve(to: pt(62, 54), control: pt(70, 54)); p.addLine(to: pt(52, 54))
    p.addQuadCurve(to: pt(45, 49), control: pt(47, 54))
    p.addQuadCurve(to: pt(39, 49), control: pt(42, 44))       // the nose pocket
    p.addQuadCurve(to: pt(32, 54), control: pt(37, 54)); p.addLine(to: pt(22, 54))
    p.addQuadCurve(to: pt(14, 46), control: pt(14, 54)); p.addLine(to: pt(14, 37))
    p.addQuadCurve(to: pt(18, 32), control: pt(14, 32))
    p.closeSubpath()
    p.move(to: pt(14, 40)); p.addLine(to: pt(8, 40))          // the strap, left and right
    p.move(to: pt(70, 40)); p.addLine(to: pt(76, 40))
    ctx.addPath(p); ctx.strokePath()
}
/// `tile`: the part of the canvas the coloured tile fills (1 = edge to edge, for iPhone; the Mac tile is smaller and rounded).
func draw(size: Int, tile: CGFloat, rounded: Bool, alpha: Bool) -> CGImage {
    let cs = CGColorSpaceCreateDeviceRGB()
    let info = alpha ? CGImageAlphaInfo.premultipliedLast.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: info)!
    let side = CGFloat(size) * tile, inset = (CGFloat(size) - side) / 2
    let rect = CGRect(x: inset, y: inset, width: side, height: side)
    ctx.setFillColor(blue)
    if rounded { ctx.addPath(CGPath(roundedRect: rect, cornerWidth: side * 0.2237, cornerHeight: side * 0.2237, transform: nil)); ctx.fillPath() } else { ctx.fill(rect) }
    let share: CGFloat = 0.74, s = side * share / 24, off = inset + (side - 24 * s) / 2
    ctx.translateBy(x: off, y: CGFloat(size) - off)   // flip so the 24 grid reads top-down like an SVG
    ctx.scaleBy(x: s, y: -s)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    ctx.setLineWidth(1.9); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    mask(ctx)
    return ctx.makeImage()!
}
let dir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("App/Resources/Assets.xcassets/AppIcon.appiconset")
func write(_ img: CGImage, _ name: String) { try! NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent(name)) }
write(draw(size: 1024, tile: 1, rounded: false, alpha: false), "icon-1024.png")
for (name, px) in [("mac-16", 16), ("mac-16@2x", 32), ("mac-32", 32), ("mac-32@2x", 64), ("mac-128", 128), ("mac-128@2x", 256), ("mac-256", 256), ("mac-256@2x", 512), ("mac-512", 512), ("mac-512@2x", 1024)] {
    write(draw(size: px, tile: 0.805, rounded: true, alpha: true), name + ".png")
}
print("wrote icons to", dir.path)
