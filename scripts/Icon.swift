import AppKit

// Draw at each target resolution so small Finder icons keep crisp edges.
func render(_ size: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: CGFloat(size) / 100, y: CGFloat(size) / 100)
    let tile = NSBezierPath(roundedRect: NSRect(x: 7, y: 7, width: 86, height: 86), xRadius: 20, yRadius: 20)
    func rgb(_ hex: Int) -> NSColor {
        NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255,
                blue: CGFloat(hex & 255) / 255, alpha: 1)
    }
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -1.6), blur: CGFloat(size) * 0.03,
                  color: NSColor.black.withAlphaComponent(0.3).cgColor)
    tile.fill()
    ctx.restoreGState()
    tile.addClip()
    NSGradient(colors: [rgb(0x393c91), rgb(0xe66b79), rgb(0xffb76a), rgb(0xffdda2)])!
        .draw(in: tile.bounds, angle: -90)
    rgb(0xfff3d0).setFill()
    NSBezierPath(ovalIn: NSRect(x: 35, y: 35, width: 35, height: 35)).fill()
    for (color, a, b, c, d) in [(0x9b547c, 65, 54, 18, 42), (0x4c4483, 28, 35, 61, 55),
                                (0x242858, 40, 38, 15, 26)] {
        let path = NSBezierPath()
        path.move(to: .zero)
        path.line(to: NSPoint(x: 0, y: a))
        path.curve(to: NSPoint(x: 100, y: d), controlPoint1: NSPoint(x: 28, y: b),
                   controlPoint2: NSPoint(x: 70, y: c))
        path.line(to: NSPoint(x: 100, y: 0))
        path.close()
        rgb(color).setFill()
        path.fill()
    }
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

@main
enum DrawIcon {
    @MainActor static func main() throws {
        let dir = URL(fileURLWithPath: CommandLine.arguments[1])
        for size in [16, 32, 128, 256, 512] {
            for scale in 1...2 {
                let name = "icon_\(size)x\(size)" + (scale == 2 ? "@2x" : "") + ".png"
                try render(size * scale).write(to: dir.appendingPathComponent(name))
            }
        }
    }
}
