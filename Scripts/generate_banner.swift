import AppKit
import CoreGraphics
import Foundation

let width: CGFloat = 1600
let height: CGFloat = 840
let colorSpace = CGColorSpaceCreateDeviceRGB()

guard let ctx = CGContext(
    data: nil,
    width: Int(width),
    height: Int(height),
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

let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
NSGraphicsContext.current = nsCtx

func drawRoundedRect(_ rect: CGRect, radius: CGFloat, fill: CGColor? = nil, stroke: CGColor? = nil, lineWidth: CGFloat = 1) {
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    if let fill = fill {
        ctx.addPath(path)
        ctx.setFillColor(fill)
        ctx.fillPath()
    }
    if let stroke = stroke {
        ctx.addPath(path)
        ctx.setStrokeColor(stroke)
        ctx.setLineWidth(lineWidth)
        ctx.strokePath()
    }
}

func drawText(_ text: String, at point: CGPoint, font: NSFont, color: NSColor, maxWidth: CGFloat? = nil, lineSpacing: CGFloat = 4) {
    let para = NSMutableParagraphStyle()
    para.lineSpacing = lineSpacing
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color,
        .paragraphStyle: para
    ]
    let attrStr = NSAttributedString(string: text, attributes: attrs)
    if let maxW = maxWidth {
        let rect = CGRect(x: point.x, y: point.y, width: maxW, height: 220)
        attrStr.draw(with: rect, options: [.usesLineFragmentOrigin, .usesFontLeading])
    } else {
        attrStr.draw(at: point)
    }
}

// 1. Background: Deep obsidian / graphite gradient with subtle warm coral ambient glow
let bgColors = [
    CGColor(red: 0.13, green: 0.14, blue: 0.17, alpha: 1.0),
    CGColor(red: 0.08, green: 0.09, blue: 0.11, alpha: 1.0)
] as CFArray
if let bgGrad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
    ctx.drawLinearGradient(
        bgGrad,
        start: CGPoint(x: 0, y: height),
        end: CGPoint(x: width, y: 0),
        options: []
    )
}

// Subtle warm coral glow behind left icon
let glowColors = [
    CGColor(red: 0.94, green: 0.34, blue: 0.25, alpha: 0.20),
    CGColor(red: 0.94, green: 0.34, blue: 0.25, alpha: 0.0)
] as CFArray
if let glow = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
    ctx.drawRadialGradient(
        glow,
        startCenter: CGPoint(x: 275, y: 500),
        startRadius: 0,
        endCenter: CGPoint(x: 275, y: 500),
        endRadius: 430,
        options: []
    )
}

// Subtle cool blue ambient glow top right
let coolGlow = [
    CGColor(red: 0.24, green: 0.52, blue: 0.92, alpha: 0.10),
    CGColor(red: 0.24, green: 0.52, blue: 0.92, alpha: 0.0)
] as CFArray
if let glow2 = CGGradient(colorsSpace: colorSpace, colors: coolGlow, locations: [0.0, 1.0]) {
    ctx.drawRadialGradient(
        glow2,
        startCenter: CGPoint(x: 1320, y: 690),
        startRadius: 0,
        endCenter: CGPoint(x: 1320, y: 690),
        endRadius: 460,
        options: []
    )
}

// Subtle grid dot pattern in background
ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.035))
for gx in stride(from: CGFloat(48), to: width, by: 48) {
    for gy in stride(from: CGFloat(48), to: height, by: 48) {
        ctx.fillEllipse(in: CGRect(x: gx - 1, y: gy - 1, width: 2, height: 2))
    }
}

// 2. Top simulated macOS menu bar pill (shows what Tempo looks like in real life)
let pillRect = CGRect(x: 96, y: height - 116, width: 326, height: 42)
drawRoundedRect(
    pillRect,
    radius: 21,
    fill: CGColor(red: 1, green: 1, blue: 1, alpha: 0.08),
    stroke: CGColor(red: 1, green: 1, blue: 1, alpha: 0.14),
    lineWidth: 1.2
)
// Red active dot
ctx.setFillColor(CGColor(red: 0.92, green: 0.32, blue: 0.25, alpha: 1.0))
ctx.fillEllipse(in: CGRect(x: pillRect.minX + 18, y: pillRect.midY - 5, width: 10, height: 10))
drawText(
    "[必须] 深度写作与思考 · 23m",
    at: CGPoint(x: pillRect.minX + 38, y: pillRect.minY + 11),
    font: NSFont.monospacedDigitSystemFont(ofSize: 16, weight: .medium),
    color: NSColor(white: 0.94, alpha: 0.95)
)

// 3. Left Hero: App Icon + Logo + Tagline
let iconPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Assets/AppIcon-1024.png"
if let iconImg = NSImage(contentsOfFile: iconPath) {
    let iconRect = CGRect(x: 78, y: 398, width: 210, height: 210)
    iconImg.draw(in: iconRect)
}

let logoFont = NSFont.systemFont(ofSize: 82, weight: .bold)
drawText(
    "Tempo",
    at: CGPoint(x: 306, y: 472),
    font: logoFont,
    color: NSColor.white
)

drawText(
    "原生 macOS 菜单栏时间流记录器",
    at: CGPoint(x: 310, y: 432),
    font: NSFont(name: "PingFangSC-Medium", size: 22) ?? NSFont.systemFont(ofSize: 22, weight: .medium),
    color: NSColor(white: 0.78, alpha: 1.0)
)

// Core philosophy statement under left hero
drawText(
    "不是催命的待办清单，而是帮你\n看见并稳住自己的专注节拍。",
    at: CGPoint(x: 96, y: 152),
    font: NSFont(name: "PingFangSC-Regular", size: 26) ?? NSFont.systemFont(ofSize: 26),
    color: NSColor(white: 0.90, alpha: 0.92),
    maxWidth: 620,
    lineSpacing: 10
)

// 5 category color dots row
let categories: [(String, CGColor)] = [
    ("必须做", CGColor(red: 0.90, green: 0.30, blue: 0.24, alpha: 1.0)),
    ("想做", CGColor(red: 0.18, green: 0.72, blue: 0.42, alpha: 1.0)),
    ("沟通打断", CGColor(red: 0.22, green: 0.54, blue: 0.92, alpha: 1.0)),
    ("杂务", CGColor(red: 0.56, green: 0.44, blue: 0.84, alpha: 1.0)),
    ("休息摸鱼", CGColor(red: 0.58, green: 0.60, blue: 0.64, alpha: 1.0))
]

var chipX: CGFloat = 96
let chipY: CGFloat = 178
let chipFont = NSFont(name: "PingFangSC-Regular", size: 14) ?? NSFont.systemFont(ofSize: 14)
for (label, color) in categories {
    let textW = (label as NSString).size(withAttributes: [.font: chipFont]).width
    let chipW: CGFloat = ceil(textW) + 42
    let rect = CGRect(x: chipX, y: chipY, width: chipW, height: 34)
    drawRoundedRect(
        rect,
        radius: 17,
        fill: CGColor(red: 1, green: 1, blue: 1, alpha: 0.06),
        stroke: CGColor(red: 1, green: 1, blue: 1, alpha: 0.12),
        lineWidth: 1
    )
    ctx.setFillColor(color)
    ctx.fillEllipse(in: CGRect(x: rect.minX + 13, y: rect.midY - 4.5, width: 9, height: 9))
    drawText(
        label,
        at: CGPoint(x: rect.minX + 28, y: rect.minY + 7),
        font: chipFont,
        color: NSColor(white: 0.88, alpha: 1.0)
    )
    chipX += chipW + 10
}

// 4. Right Column: 3 Design Philosophy Cards
let cards: [(title: String, subtitle: String, desc: String, accent: CGColor)] = [
    (
        "单线程锚点 · 柳比歇夫时间流",
        "SINGLE-THREADED LOGGING",
        "同一时刻只锚定一件事，配合事后切分、离开提醒与空档补录，把隐形时间黑洞显影成清晰账本。",
        CGColor(red: 0.90, green: 0.30, blue: 0.24, alpha: 1.0)
    ),
    (
        "普雷马克节律 · 上下午对照",
        "PREMACK PRINCIPLE & ENERGY",
        "用「必须做」换取「想做」奖励，上下午时长实时对照，一眼看穿黄金专注时段是否被切碎。",
        CGColor(red: 0.18, green: 0.72, blue: 0.42, alpha: 1.0)
    ),
    (
        "本地纯文本 · 零权限应用足迹",
        "LOCAL MARKDOWN FOR AI REVIEW",
        "按天落盘标准 Markdown，无感统计前台 App 使用，不联网不锁死数据，随时直接交给 AI 复盘。",
        CGColor(red: 0.22, green: 0.54, blue: 0.92, alpha: 1.0)
    )
]

let cardX: CGFloat = 820
let cardW: CGFloat = 684
let cardH: CGFloat = 176
let cardGap: CGFloat = 24
let topCardY: CGFloat = 556

for (idx, card) in cards.enumerated() {
    let y = topCardY - CGFloat(idx) * (cardH + cardGap)
    let rect = CGRect(x: cardX, y: y, width: cardW, height: cardH)
    drawRoundedRect(
        rect,
        radius: 20,
        fill: CGColor(red: 1, green: 1, blue: 1, alpha: 0.055),
        stroke: CGColor(red: 1, green: 1, blue: 1, alpha: 0.11),
        lineWidth: 1.2
    )

    // Left vertical accent bar
    drawRoundedRect(
        CGRect(x: rect.minX + 22, y: rect.minY + 34, width: 5, height: rect.height - 68),
        radius: 2.5,
        fill: card.accent
    )

    drawText(
        card.subtitle,
        at: CGPoint(x: rect.minX + 46, y: rect.maxY - 40),
        font: NSFont.monospacedSystemFont(ofSize: 11, weight: .semibold),
        color: NSColor(white: 0.55, alpha: 1.0)
    )

    drawText(
        card.title,
        at: CGPoint(x: rect.minX + 46, y: rect.maxY - 78),
        font: NSFont(name: "PingFangSC-Semibold", size: 22) ?? NSFont.systemFont(ofSize: 22, weight: .semibold),
        color: NSColor.white
    )

    drawText(
        card.desc,
        at: CGPoint(x: rect.minX + 46, y: rect.minY - 122),
        font: NSFont(name: "PingFangSC-Regular", size: 16) ?? NSFont.systemFont(ofSize: 16),
        color: NSColor(white: 0.74, alpha: 1.0),
        maxWidth: rect.width - 78,
        lineSpacing: 6
    )
}

// 5. Subtle footer bar
drawText(
    "Pure Swift & SwiftUI   ·   Universal Binary (Apple Silicon + Intel)   ·   ~2 MB   ·   MIT License",
    at: CGPoint(x: 96, y: 54),
    font: NSFont.monospacedSystemFont(ofSize: 13, weight: .regular),
    color: NSColor(white: 0.45, alpha: 1.0)
)

let outputPath = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "docs/banner.png"
guard let cgImage = ctx.makeImage() else { fatalError("Failed to make CGImage") }
let rep = NSBitmapImageRep(cgImage: cgImage)
guard let pngData = rep.representation(using: .png, properties: [:]) else { fatalError("Failed to encode PNG") }
try pngData.write(to: URL(fileURLWithPath: outputPath))
print("Generated \(outputPath)")
