import Cocoa

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: generate_icon.swift <output.icns>\n", stderr)
    exit(1)
}

let outputURL = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)

func renderIcon(pixelSize: Int) -> Data? {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }
    rep.size = NSSize(width: pixelSize, height: pixelSize)

    NSGraphicsContext.saveGraphicsState()
    guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext

    let s = CGFloat(pixelSize)
    let inset = s * 0.08
    let cardRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = cardRect.width * 0.22

    // Rounded-square macOS icon background with subtle blue gradient
    let bgPath = CGPath(roundedRect: cardRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
    cg.saveGState()
    cg.addPath(bgPath)
    cg.clip()

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let colors = [
        CGColor(red: 0.16, green: 0.56, blue: 0.98, alpha: 1.0),
        CGColor(red: 0.07, green: 0.34, blue: 0.80, alpha: 1.0)
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0]) {
        cg.drawLinearGradient(
            gradient,
            start: CGPoint(x: s * 0.5, y: cardRect.maxY),
            end: CGPoint(x: s * 0.5, y: cardRect.minY),
            options: []
        )
    }
    cg.restoreGState()

    // Subtle inner border highlight
    cg.saveGState()
    cg.addPath(bgPath)
    cg.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.22))
    cg.setLineWidth(max(1.0, s * 0.015))
    cg.strokePath()
    cg.restoreGState()

    // White document sheet with folded top-right corner
    let docW = s * 0.44
    let docH = s * 0.54
    let docX = s * 0.25
    let docY = s * 0.23
    let fold = s * 0.12
    let docRadius = s * 0.04

    let docPath = CGMutablePath()
    docPath.move(to: CGPoint(x: docX + docRadius, y: docY))
    docPath.addLine(to: CGPoint(x: docX + docW - docRadius, y: docY))
    docPath.addQuadCurve(to: CGPoint(x: docX + docW, y: docY + docRadius), control: CGPoint(x: docX + docW, y: docY))
    docPath.addLine(to: CGPoint(x: docX + docW, y: docY + docH - fold))
    docPath.addLine(to: CGPoint(x: docX + docW - fold, y: docY + docH))
    docPath.addLine(to: CGPoint(x: docX + docRadius, y: docY + docH))
    docPath.addQuadCurve(to: CGPoint(x: docX, y: docY + docH - docRadius), control: CGPoint(x: docX, y: docY + docH))
    docPath.addLine(to: CGPoint(x: docX, y: docY + docRadius))
    docPath.addQuadCurve(to: CGPoint(x: docX + docRadius, y: docY), control: CGPoint(x: docX, y: docY))
    docPath.closeSubpath()

    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -s * 0.02), blur: s * 0.05, color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.25))
    cg.addPath(docPath)
    cg.setFillColor(CGColor(red: 0.98, green: 0.99, blue: 1.0, alpha: 1.0))
    cg.fillPath()
    cg.restoreGState()

    // Folded corner triangle
    let foldPath = CGMutablePath()
    foldPath.move(to: CGPoint(x: docX + docW - fold, y: docY + docH))
    foldPath.addLine(to: CGPoint(x: docX + docW - fold, y: docY + docH - fold))
    foldPath.addLine(to: CGPoint(x: docX + docW, y: docY + docH - fold))
    foldPath.closeSubpath()
    cg.addPath(foldPath)
    cg.setFillColor(CGColor(red: 0.80, green: 0.88, blue: 0.98, alpha: 1.0))
    cg.fillPath()

    // Subtle document lines
    cg.setStrokeColor(CGColor(red: 0.65, green: 0.76, blue: 0.90, alpha: 0.85))
    cg.setLineCap(.round)
    cg.setLineWidth(max(1.0, s * 0.028))
    let lineX1 = docX + docW * 0.20
    let lineX2 = docX + docW * 0.76
    for (idx, factor) in [0.56, 0.42, 0.28].enumerated() {
        let y = docY + docH * factor
        let endX = idx == 2 ? (docX + docW * 0.56) : lineX2
        cg.move(to: CGPoint(x: lineX1, y: y))
        cg.addLine(to: CGPoint(x: endX, y: y))
        cg.strokePath()
    }

    // Green/teal "+" badge at bottom-right
    let badgeRadius = s * 0.165
    let badgeCenter = CGPoint(x: s * 0.68, y: s * 0.30)
    let badgeRect = CGRect(
        x: badgeCenter.x - badgeRadius,
        y: badgeCenter.y - badgeRadius,
        width: badgeRadius * 2,
        height: badgeRadius * 2
    )
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -s * 0.015), blur: s * 0.04, color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.28))
    cg.addEllipse(in: badgeRect)
    cg.setFillColor(CGColor(red: 0.13, green: 0.74, blue: 0.52, alpha: 1.0))
    cg.fillPath()
    cg.restoreGState()

    // White "+" stroke inside badge
    let arm = badgeRadius * 0.48
    cg.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    cg.setLineCap(.round)
    cg.setLineWidth(max(1.5, s * 0.055))
    cg.move(to: CGPoint(x: badgeCenter.x - arm, y: badgeCenter.y))
    cg.addLine(to: CGPoint(x: badgeCenter.x + arm, y: badgeCenter.y))
    cg.move(to: CGPoint(x: badgeCenter.x, y: badgeCenter.y - arm))
    cg.addLine(to: CGPoint(x: badgeCenter.x, y: badgeCenter.y + arm))
    cg.strokePath()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

// Standard Apple PNG-backed ICNS OSType chunks
let specs: [(String, Int)] = [
    ("icp4", 16),
    ("icp5", 32),
    ("ic11", 32),
    ("icp6", 64),
    ("ic12", 64),
    ("ic07", 128),
    ("ic13", 256),
    ("ic08", 256),
    ("ic14", 512),
    ("ic09", 512),
    ("ic10", 1024)
]

func appendBigEndianUInt32(_ value: UInt32, to data: inout Data) {
    var be = value.bigEndian
    withUnsafeBytes(of: &be) { data.append(contentsOf: $0) }
}

var body = Data()
for (chunkType, px) in specs {
    guard let pngData = renderIcon(pixelSize: px) else {
        fputs("Failed to render \(chunkType) (\(px)px)\n", stderr)
        exit(1)
    }
    guard let typeBytes = chunkType.data(using: .ascii), typeBytes.count == 4 else {
        fputs("Invalid chunk type \(chunkType)\n", stderr)
        exit(1)
    }
    body.append(typeBytes)
    appendBigEndianUInt32(UInt32(8 + pngData.count), to: &body)
    body.append(pngData)
}

var icnsData = Data("icns".utf8)
appendBigEndianUInt32(UInt32(8 + body.count), to: &icnsData)
icnsData.append(body)

try icnsData.write(to: outputURL, options: .atomic)
print("Generated \(outputURL.path) (\(icnsData.count) bytes)")
