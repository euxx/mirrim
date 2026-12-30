import AppKit

func rgb(_ hex: Int) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
        blue: CGFloat(hex & 255) / 255, alpha: 1)
}
func drawIcon() {
    let plate = NSBezierPath(
        roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowBlurRadius = 22
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.25)
    shadow.shadowOffset = NSSize(width: 0, height: -12)
    shadow.set()
    rgb(0x686868).setFill()
    plate.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(colors: [rgb(0xaaaaaa), rgb(0x767676), rgb(0x484848)])!.draw(in: plate, angle: -65)
    NSColor.white.withAlphaComponent(0.32).setStroke()
    plate.lineWidth = 3
    plate.stroke()
    let t = NSAffineTransform()
    t.translateX(by: 512, yBy: 584)
    t.concat()
    let face = NSBezierPath(
        roundedRect: NSRect(x: -234, y: -234, width: 468, height: 468), xRadius: 117, yRadius: 117)
    let grip = NSBezierPath(
        roundedRect: NSRect(x: -44, y: -378, width: 88, height: 175), xRadius: 44, yRadius: 44)
    NSGraphicsContext.saveGraphicsState()
    let shade = NSShadow()
    shade.shadowBlurRadius = 20
    shade.shadowColor = NSColor.black.withAlphaComponent(0.32)
    shade.shadowOffset = NSSize(width: 0, height: -14)
    shade.set()
    NSColor.white.setFill()
    grip.fill()
    face.fill()
    NSGraphicsContext.restoreGraphicsState()
    let inner = NSBezierPath(
        roundedRect: NSRect(x: -184, y: -184, width: 368, height: 368), xRadius: 67, yRadius: 67)
    NSGradient(colors: [rgb(0x999999), rgb(0xbfbfbf), rgb(0xe5e5e5)])!.draw(in: inner, angle: 108)
    NSColor.white.withAlphaComponent(0.88).setStroke()
    let shine = NSBezierPath()
    shine.lineWidth = 38
    shine.lineCapStyle = .round
    shine.move(to: NSPoint(x: -90, y: -36))
    shine.line(to: NSPoint(x: 27, y: 99))
    shine.move(to: NSPoint(x: -18, y: -90))
    shine.line(to: NSPoint(x: 81, y: 27))
    shine.stroke()
}
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let w = size * scale
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: w, bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0,
            bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)!
        let factor = CGFloat(w) / 1024
        NSGraphicsContext.current!.cgContext.scaleBy(x: factor, y: factor)
        drawIcon()
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 2 ? "@2x" : ""
        try rep.representation(using: .png, properties: [:])!.write(
            to: URL(filePath: ".build/Mirrim.iconset/icon_\(size)x\(size)\(suffix).png"))
    }
}
