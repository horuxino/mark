import AppKit
import CoreGraphics
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: swift generate_icon.swift <output_iconset_dir>\n", stderr)
    exit(1)
}

let iconsetURL = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)

func renderIcon(pixelSize: Int) -> Data {
    let size = CGFloat(pixelSize)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: pixelSize,
        height: pixelSize,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        fatalError("Failed to create CGContext")
    }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high

    // Standard macOS icon inset (~10% padding for squircle silhouette)
    let inset = size * 0.0975
    let cardRect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let cornerRadius = cardRect.width * 0.225
    let cardPath = CGPath(roundedRect: cardRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Subtle soft drop shadow
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -size * 0.018),
        blur: size * 0.036,
        color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.22)
    )
    ctx.setFillColor(CGColor(red: 0.985, green: 0.980, blue: 0.970, alpha: 1.0))
    ctx.addPath(cardPath)
    ctx.fillPath()
    ctx.restoreGState()

    // Clip to squircle for warm editorial paper gradient
    ctx.saveGState()
    ctx.addPath(cardPath)
    ctx.clip()

    let gradColors = [
        CGColor(red: 0.996, green: 0.993, blue: 0.986, alpha: 1.0),
        CGColor(red: 0.949, green: 0.941, blue: 0.925, alpha: 1.0)
    ] as CFArray
    let grad = CGGradient(colorsSpace: colorSpace, colors: gradColors, locations: [0.0, 1.0])!
    ctx.drawLinearGradient(
        grad,
        start: CGPoint(x: cardRect.midX, y: cardRect.maxY),
        end: CGPoint(x: cardRect.midX, y: cardRect.minY),
        options: []
    )

    // Subtle subtle top inner gloss line
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.85))
    ctx.setLineWidth(max(1, size * 0.004))
    ctx.addPath(cardPath)
    ctx.strokePath()

    // Refined editorial ruled-paper accent lines (very subtle)
    let inkColor = CGColor(red: 0.11, green: 0.106, blue: 0.098, alpha: 1.0)
    let accentColor = CGColor(red: 0.0, green: 0.40, blue: 0.80, alpha: 1.0)

    // Draw bold, clean geometric "M" mark inspired by Apple/editorial typography
    let w = cardRect.width
    let h = cardRect.height
    let ox = cardRect.minX
    let oy = cardRect.minY

    let leftX = ox + w * 0.23
    let rightX = ox + w * 0.77
    let midX = ox + w * 0.50
    let topY = oy + h * 0.70
    let botY = oy + h * 0.30
    let valleyY = oy + h * 0.43

    let strokeW = w * 0.088

    ctx.saveGState()
    ctx.setStrokeColor(inkColor)
    ctx.setLineWidth(strokeW)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    let mPath = CGMutablePath()
    mPath.move(to: CGPoint(x: leftX, y: botY))
    mPath.addLine(to: CGPoint(x: leftX, y: topY))
    mPath.addLine(to: CGPoint(x: midX, y: valleyY))
    mPath.addLine(to: CGPoint(x: rightX, y: topY))
    mPath.addLine(to: CGPoint(x: rightX, y: botY))
    ctx.addPath(mPath)
    ctx.strokePath()
    ctx.restoreGState()

    // Signature minimalist ink-blue editorial dot/accent pill beneath the M valley
    let pillW = w * 0.17
    let pillH = w * 0.056
    let pillRect = CGRect(
        x: midX - pillW / 2,
        y: oy + h * 0.165,
        width: pillW,
        height: pillH
    )
    let pillPath = CGPath(roundedRect: pillRect, cornerWidth: pillH / 2, cornerHeight: pillH / 2, transform: nil)
    ctx.setFillColor(accentColor)
    ctx.addPath(pillPath)
    ctx.fillPath()

    ctx.restoreGState()

    // Crisp hairline outer rim
    ctx.setStrokeColor(CGColor(red: 0.11, green: 0.106, blue: 0.098, alpha: 0.12))
    ctx.setLineWidth(max(1, size * 0.0025))
    ctx.addPath(cardPath)
    ctx.strokePath()

    guard let cgImage = ctx.makeImage() else {
        fatalError("Failed to make CGImage")
    }
    let rep = NSBitmapImageRep(cgImage: cgImage)
    rep.size = NSSize(width: pixelSize, height: pixelSize)
    guard let png = rep.representation(using: .png, properties: [:]) else {
        fatalError("Failed to encode PNG")
    }
    return png
}

let entries: [(String, Int)] = [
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

for (filename, px) in entries {
    let data = renderIcon(pixelSize: px)
    try data.write(to: iconsetURL.appendingPathComponent(filename))
}

print("Generated iconset at \(iconsetURL.path)")
