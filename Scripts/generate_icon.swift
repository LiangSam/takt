import AppKit
import CoreGraphics
import Foundation

let size: CGFloat = 1024
let colorSpace = CGColorSpaceCreateDeviceRGB()

guard let ctx = CGContext(
    data: nil,
    width: Int(size),
    height: Int(size),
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

// macOS HIG icon body: 824x824 centered inside 1024x1024
let inset: CGFloat = 100
let bodyRect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
let cornerRadius: CGFloat = 185

func roundedRectPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

// 1. Soft drop shadow behind icon body
ctx.saveGState()
ctx.setShadow(
    offset: CGSize(width: 0, height: -18),
    blur: 36,
    color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.42)
)
ctx.addPath(roundedRectPath(bodyRect, radius: cornerRadius))
ctx.setFillColor(CGColor(red: 0.10, green: 0.11, blue: 0.14, alpha: 1.0))
ctx.fillPath()
ctx.restoreGState()

// 2. Clipped icon body with dark graphite gradient
ctx.saveGState()
ctx.addPath(roundedRectPath(bodyRect, radius: cornerRadius))
ctx.clip()

let bgColors = [
    CGColor(red: 0.21, green: 0.22, blue: 0.26, alpha: 1.0), // Top graphite
    CGColor(red: 0.11, green: 0.12, blue: 0.15, alpha: 1.0), // Mid
    CGColor(red: 0.08, green: 0.09, blue: 0.11, alpha: 1.0)  // Bottom obsidian
] as CFArray
let bgLocations: [CGFloat] = [0.0, 0.55, 1.0]
if let bgGradient = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: bgLocations) {
    ctx.drawLinearGradient(
        bgGradient,
        start: CGPoint(x: size / 2, y: bodyRect.maxY),
        end: CGPoint(x: size / 2, y: bodyRect.minY),
        options: []
    )
}

// Subtle top radial sheen
let sheenColors = [
    CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.08),
    CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.0)
] as CFArray
if let sheen = CGGradient(colorsSpace: colorSpace, colors: sheenColors, locations: [0.0, 1.0]) {
    ctx.drawRadialGradient(
        sheen,
        startCenter: CGPoint(x: size / 2, y: bodyRect.maxY + 80),
        startRadius: 0,
        endCenter: CGPoint(x: size / 2, y: bodyRect.maxY - 60),
        endRadius: 560,
        options: []
    )
}

// Subtle inner specular border
ctx.addPath(roundedRectPath(bodyRect.insetBy(dx: 2, dy: 2), radius: cornerRadius - 2))
ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.14))
ctx.setLineWidth(3.5)
ctx.strokePath()

// 3. Minimalist dial elements centered
let center = CGPoint(x: size / 2, y: size / 2)
let trackRadius: CGFloat = 258

// Subtle dial track ring
ctx.addArc(center: center, radius: trackRadius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.10))
ctx.setLineWidth(34)
ctx.strokePath()

// 12 precision ticks inside the track
for i in 0..<12 {
    let angle = CGFloat.pi / 2 - CGFloat(i) * (CGFloat.pi * 2 / 12)
    let isMajor = (i % 3 == 0)
    let outerR: CGFloat = trackRadius - 42
    let innerR: CGFloat = isMajor ? outerR - 30 : outerR - 16
    let p1 = CGPoint(x: center.x + cos(angle) * innerR, y: center.y + sin(angle) * innerR)
    let p2 = CGPoint(x: center.x + cos(angle) * outerR, y: center.y + sin(angle) * outerR)

    ctx.beginPath()
    ctx.move(to: p1)
    ctx.addLine(to: p2)
    ctx.setLineCap(.round)
    ctx.setLineWidth(isMajor ? 9 : 5.5)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: isMajor ? 0.55 : 0.25))
    ctx.strokePath()
}

// 4. Luminous coral-red -> warm amber focused time arc (from 12 o'clock clockwise ~125 deg)
let startAngle: CGFloat = .pi / 2
let sweepAngle: CGFloat = -.pi * 0.68 // ~122 degrees clockwise
let endAngle: CGFloat = startAngle + sweepAngle

// Soft glow under the arc
ctx.saveGState()
ctx.setShadow(
    offset: .zero,
    blur: 32,
    color: CGColor(red: 0.96, green: 0.36, blue: 0.26, alpha: 0.55)
)
ctx.addArc(center: center, radius: trackRadius, startAngle: startAngle, endAngle: endAngle, clockwise: true)
ctx.setLineCap(.round)
ctx.setLineWidth(34)
ctx.setStrokeColor(CGColor(red: 0.94, green: 0.34, blue: 0.26, alpha: 1.0))
ctx.strokePath()
ctx.restoreGState()

// Smooth gradient along the arc by stroking a clipped path
ctx.saveGState()
let arcPath = CGMutablePath()
arcPath.addArc(center: center, radius: trackRadius, startAngle: startAngle, endAngle: endAngle, clockwise: true)
let strokedArc = arcPath.copy(strokingWithWidth: 34, lineCap: .round, lineJoin: .round, miterLimit: 10)
ctx.addPath(strokedArc)
ctx.clip()

let arcColors = [
    CGColor(red: 0.99, green: 0.48, blue: 0.28, alpha: 1.0), // Warm amber-coral
    CGColor(red: 0.90, green: 0.27, blue: 0.25, alpha: 1.0)  // Crisp coral-red
] as CFArray
if let arcGradient = CGGradient(colorsSpace: colorSpace, colors: arcColors, locations: [0.0, 1.0]) {
    ctx.drawLinearGradient(
        arcGradient,
        start: CGPoint(x: center.x - 40, y: center.y + trackRadius + 40),
        end: CGPoint(x: center.x + trackRadius + 60, y: center.y - 220),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
}
ctx.restoreGState()

// 5. Crisp white minimalist hand pointing toward end of arc
let handLength: CGFloat = trackRadius - 56
let tailLength: CGFloat = 46
let handTip = CGPoint(x: center.x + cos(endAngle) * handLength, y: center.y + sin(endAngle) * handLength)
let handTail = CGPoint(x: center.x - cos(endAngle) * tailLength, y: center.y - sin(endAngle) * tailLength)

ctx.saveGState()
ctx.setShadow(
    offset: CGSize(width: 0, height: -4),
    blur: 10,
    color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.45)
)
ctx.beginPath()
ctx.move(to: handTail)
ctx.addLine(to: handTip)
ctx.setLineCap(.round)
ctx.setLineWidth(18)
ctx.setStrokeColor(CGColor(red: 0.97, green: 0.97, blue: 0.98, alpha: 1.0))
ctx.strokePath()
ctx.restoreGState()

// 6. Center pivot dot
let outerPivotR: CGFloat = 28
ctx.addEllipse(in: CGRect(x: center.x - outerPivotR, y: center.y - outerPivotR, width: outerPivotR * 2, height: outerPivotR * 2))
ctx.setFillColor(CGColor(red: 0.98, green: 0.98, blue: 0.99, alpha: 1.0))
ctx.fillPath()

let innerPivotR: CGFloat = 11
ctx.addEllipse(in: CGRect(x: center.x - innerPivotR, y: center.y - innerPivotR, width: innerPivotR * 2, height: innerPivotR * 2))
ctx.setFillColor(CGColor(red: 0.92, green: 0.30, blue: 0.25, alpha: 1.0))
ctx.fillPath()

ctx.restoreGState()

// Save 1024px PNG
let outputPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon-1024.png"
guard let cgImage = ctx.makeImage() else {
    fatalError("Failed to make CGImage")
}

func resizedPNGData(from image: CGImage, pixels: Int) -> Data {
    guard let smallCtx = CGContext(
        data: nil,
        width: pixels,
        height: pixels,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        fatalError("Failed to create resize context")
    }
    smallCtx.interpolationQuality = .high
    smallCtx.draw(image, in: CGRect(x: 0, y: 0, width: pixels, height: pixels))
    guard let scaled = smallCtx.makeImage() else { fatalError("Failed to make scaled image") }
    let rep = NSBitmapImageRep(cgImage: scaled)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        fatalError("Failed to encode PNG")
    }
    return data
}

let png1024 = resizedPNGData(from: cgImage, pixels: 1024)
try png1024.write(to: URL(fileURLWithPath: outputPath))
print("Generated \(outputPath)")

// Also write standard Apple .icns if second argument provided
if CommandLine.arguments.count > 2 {
    let icnsPath = CommandLine.arguments[2]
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

    var body = Data()
    for (fourCC, px) in specs {
        let png = (px == 1024) ? png1024 : resizedPNGData(from: cgImage, pixels: px)
        var chunk = Data()
        chunk.append(contentsOf: fourCC.utf8)
        var length = UInt32(png.count + 8).bigEndian
        withUnsafeBytes(of: &length) { chunk.append(contentsOf: $0) }
        chunk.append(png)
        body.append(chunk)
    }

    var icns = Data()
    icns.append(contentsOf: "icns".utf8)
    var totalLen = UInt32(body.count + 8).bigEndian
    withUnsafeBytes(of: &totalLen) { icns.append(contentsOf: $0) }
    icns.append(body)

    try icns.write(to: URL(fileURLWithPath: icnsPath))
    print("Generated \(icnsPath)")
}
