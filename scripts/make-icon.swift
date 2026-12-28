// Gera Support/AppIcon.icns. Uso: swift scripts/make-icon.swift [arquivo.png para conferência]
import AppKit

func render(_ pixels: Int) -> NSBitmapImageRep {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                                  samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                  bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let scale = CGFloat(pixels) / 1024
    NSAffineTransform(transform: AffineTransform(scale: scale)).concat()

    let tile = NSBezierPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    NSGradient(starting: NSColor(srgbRed: 0.16, green: 0.19, blue: 0.29, alpha: 1),
               ending: NSColor(srgbRed: 0.05, green: 0.06, blue: 0.11, alpha: 1))!.draw(in: tile, angle: -90)

    let center = CGPoint(x: 512, y: 512), radius: CGFloat = 270
    func arc(_ from: CGFloat, _ to: CGFloat, _ color: NSColor) {
        let path = NSBezierPath()
        path.appendArc(withCenter: center, radius: radius, startAngle: from, endAngle: to, clockwise: true)
        path.lineWidth = 64
        path.lineCapStyle = .round
        color.setStroke()
        path.stroke()
    }
    arc(225, -45, NSColor(white: 1, alpha: 0.12))
    arc(225, 60, NSColor(srgbRed: 0.20, green: 0.78, blue: 0.95, alpha: 1))

    let line = NSBezierPath()
    line.move(to: CGPoint(x: 356, y: 500))
    for point in [(430, 500), (482, 610), (548, 390), (598, 500), (668, 500)] {
        line.line(to: CGPoint(x: point.0, y: point.1))
    }
    line.lineWidth = 40
    line.lineCapStyle = .round
    line.lineJoinStyle = .round
    NSColor.white.setStroke()
    line.stroke()
    return bitmap
}

func png(_ pixels: Int) -> Data { render(pixels).representation(using: .png, properties: [:])! }

if CommandLine.arguments.count > 1 { try png(512).write(to: URL(filePath: CommandLine.arguments[1])) }
let folder = FileManager.default.temporaryDirectory.appending(path: "AppIcon-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    try png(size).write(to: folder.appending(path: "icon_\(size)x\(size).png"))
    try png(size * 2).write(to: folder.appending(path: "icon_\(size)x\(size)@2x.png"))
}
let tool = Process()
tool.executableURL = URL(filePath: "/usr/bin/iconutil")
tool.arguments = ["-c", "icns", folder.path(), "-o", "Support/AppIcon.icns"]
try tool.run()
tool.waitUntilExit()
try FileManager.default.removeItem(at: folder)
exit(tool.terminationStatus)
