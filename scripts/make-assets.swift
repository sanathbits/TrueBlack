// Generates the TrueBlack logo, app icon and README images.
// Usage: swiftc -O scripts/make-assets.swift -o /tmp/make-assets && /tmp/make-assets <repo-root>
import AppKit

let root = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")
let assets = root.appendingPathComponent("assets")
try? FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)

// MARK: - Helpers

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255,
            green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255, alpha: a)
}

/// Top-left origin, sRGB, transparent.
func makeContext(_ w: Int, _ h: Int) -> CGContext {
    let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.translateBy(x: 0, y: CGFloat(h))
    ctx.scaleBy(x: 1, y: -1)
    return ctx
}

func save(_ ctx: CGContext, _ url: URL) {
    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    try! rep.representation(using: .png, properties: [:])!.write(to: url)
    print("wrote \(url.path)")
}

func text(_ ctx: CGContext, _ string: String, at p: CGPoint, size: CGFloat,
          weight: NSFont.Weight = .regular, color: UInt32 = 0xFFFFFF) {
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
    NSAttributedString(string: string, attributes: [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: NSColor(cgColor: rgb(color))!,
        .kern: weight == .bold ? -size * 0.02 : 0,
    ]).draw(at: p)
    NSGraphicsContext.restoreGraphicsState()
}

/// Same curve as GammaController.curve.
func trueBlackCurve(_ x: Double, strength: Double) -> Double {
    let t = strength * 0.14, k = min(1, 2.5 * t)
    if t <= 0 || x >= k { return x }
    if x <= t { return 0 }
    let u = (x - t) / (k - t), a = -t / k
    return k * (a * u * u + (1 - a) * u)
}

// MARK: - Icon (drawn on the 1024 macOS icon grid)

func drawIcon(_ ctx: CGContext, at origin: CGPoint, size: CGFloat) {
    ctx.saveGState()
    ctx.translateBy(x: origin.x, y: origin.y)
    ctx.scaleBy(x: size / 1024, y: size / 1024)

    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let squircle = CGPath(roundedRect: body, cornerWidth: 185, cornerHeight: 185, transform: nil)

    // Drop shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12 * size / 1024), blur: 28 * size / 1024, color: rgb(0, 0.45))
    ctx.addPath(squircle)
    ctx.setFillColor(rgb(0x000000))
    ctx.fillPath()
    ctx.restoreGState()

    // Body: faint top sheen fading into pure black
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()
    let sheen = CGGradient(colorsSpace: nil, colors: [rgb(0x232325), rgb(0x000000)] as CFArray, locations: [0, 0.55])!
    ctx.drawLinearGradient(sheen, start: CGPoint(x: 512, y: 100), end: CGPoint(x: 512, y: 924), options: [])
    ctx.restoreGState()

    ctx.addPath(CGPath(roundedRect: body.insetBy(dx: 3, dy: 3), cornerWidth: 182, cornerHeight: 182, transform: nil))
    ctx.setStrokeColor(rgb(0x3A3A3C))
    ctx.setLineWidth(6)
    ctx.strokePath()

    // Half-lit disc: left = lit pixels, right = pixels switched off
    let c = CGPoint(x: 512, y: 512), r: CGFloat = 262
    let disc = CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)
    ctx.saveGState()
    ctx.addEllipse(in: disc)
    ctx.clip()
    ctx.setFillColor(rgb(0xF5F5F7))
    ctx.fill(CGRect(x: c.x - r, y: c.y - r, width: r, height: 2 * r))
    ctx.setFillColor(rgb(0x000000))
    ctx.fill(CGRect(x: c.x, y: c.y - r, width: r, height: 2 * r))
    ctx.restoreGState()

    ctx.setStrokeColor(rgb(0xF5F5F7))
    ctx.setLineWidth(26)
    ctx.strokeEllipse(in: disc)

    // Green energy bolt in the dark half
    let bx: CGFloat = 548, by: CGFloat = 368, bw: CGFloat = 150, bh: CGFloat = 288
    let pts: [(CGFloat, CGFloat)] = [(0.66, 0), (0.05, 0.58), (0.44, 0.58), (0.30, 1.0), (0.95, 0.38), (0.56, 0.38), (0.78, 0)]
    let bolt = CGMutablePath()
    bolt.addLines(between: pts.map { CGPoint(x: bx + $0.0 * bw, y: by + $0.1 * bh) })
    bolt.closeSubpath()
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 40 * size / 1024, color: rgb(0x30D158, 0.55))
    ctx.addPath(bolt)
    ctx.setFillColor(rgb(0x30D158))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.restoreGState()
}

// Logo / icon master
let icon = makeContext(1024, 1024)
drawIcon(icon, at: .zero, size: 1024)
save(icon, assets.appendingPathComponent("logo.png"))

// MARK: - Social preview (GitHub recommends 1280×640)

let social = makeContext(1280, 640)
social.setFillColor(rgb(0x000000))
social.fill(CGRect(x: 0, y: 0, width: 1280, height: 640))
drawIcon(social, at: CGPoint(x: 40, y: 100), size: 440)
text(social, "TrueBlack", at: CGPoint(x: 500, y: 165), size: 112, weight: .bold)
text(social, "True black for OLED MacBook Pro", at: CGPoint(x: 506, y: 310), size: 42, weight: .medium, color: 0xD1D1D6)
text(social, "Turn near-black into pixels-off black.", at: CGPoint(x: 506, y: 375), size: 32, color: 0x8E8E93)
text(social, "Longer battery life  ·  Menu bar app  ·  Free & open source", at: CGPoint(x: 506, y: 440), size: 26, weight: .medium, color: 0x30D158)
save(social, assets.appendingPathComponent("social-preview.png"))

// MARK: - Before / after strip

let w = 1200, h = 330
let ba = makeContext(w, h)
ba.setFillColor(rgb(0x1C1C1E))
ba.fill(CGRect(x: 0, y: 0, width: w, height: h))
let stripX: CGFloat = 40, stripW: CGFloat = CGFloat(w) - 80, steps = 32
func strip(y: CGFloat, label: String, map: (Double) -> Double) {
    text(ba, label, at: CGPoint(x: stripX, y: y - 44), size: 24, weight: .semibold, color: 0xE5E5EA)
    let sw = stripW / CGFloat(steps)
    for i in 0..<steps {
        let v = map(Double(i) / Double(steps - 1))
        ba.setFillColor(CGColor(srgbRed: v, green: v, blue: v, alpha: 1))
        ba.fill(CGRect(x: stripX + CGFloat(i) * sw, y: y, width: sw + 0.5, height: 70))
    }
}
strip(y: 70, label: "Before — dark-mode greys keep OLED pixels lit") { $0 }
strip(y: 220, label: "After TrueBlack — near-black switches off, everything else is untouched") { trueBlackCurve($0, strength: 1.0) }
save(ba, assets.appendingPathComponent("before-after.png"))

// MARK: - App icon (.icns)

let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try! FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = base * scale
        let ctx = makeContext(px, px)
        drawIcon(ctx, at: .zero, size: CGFloat(px))
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
        try! rep.representation(using: .png, properties: [:])!.write(to: iconset.appendingPathComponent(name))
    }
}
let icns = root.appendingPathComponent("Resources/AppIcon.icns")
let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconset.path, "-o", icns.path]
try! task.run()
task.waitUntilExit()
print(task.terminationStatus == 0 ? "wrote \(icns.path)" : "iconutil failed")
