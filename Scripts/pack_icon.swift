import AppKit
import CoreGraphics
import Foundation

guard CommandLine.arguments.count >= 4 else {
    fatalError("Usage: swift pack_icon.swift <input_image> <output_png_1024> <output_icns>")
}

let inputPath = CommandLine.arguments[1]
let outputPNG = CommandLine.arguments[2]
let outputICNS = CommandLine.arguments[3]

guard let nsImage = NSImage(contentsOfFile: inputPath),
      let srcCG = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fatalError("Failed to load image: \(inputPath)")
}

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
let squirclePath = CGPath(roundedRect: bodyRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

// 1. Soft macOS drop shadow
ctx.saveGState()
ctx.setShadow(
    offset: CGSize(width: 0, height: -16),
    blur: 32,
    color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.24)
)
ctx.addPath(squirclePath)
ctx.setFillColor(CGColor(red: 0.96, green: 0.97, blue: 0.98, alpha: 1.0))
ctx.fillPath()
ctx.restoreGState()

// 2. Clipped icon artwork
ctx.saveGState()
ctx.addPath(squirclePath)
ctx.clip()
ctx.draw(srcCG, in: bodyRect)

// Crisp subtle outer rim for light-mode contrast
let rimPath = CGPath(roundedRect: bodyRect.insetBy(dx: 1.5, dy: 1.5), cornerWidth: cornerRadius - 1.5, cornerHeight: cornerRadius - 1.5, transform: nil)
ctx.addPath(rimPath)
ctx.setStrokeColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.08))
ctx.setLineWidth(3)
ctx.strokePath()
ctx.restoreGState()

guard let finalCG = ctx.makeImage() else {
    fatalError("Failed to make final CGImage")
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

let png1024 = resizedPNGData(from: finalCG, pixels: 1024)
try png1024.write(to: URL(fileURLWithPath: outputPNG))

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
    let png = (px == 1024) ? png1024 : resizedPNGData(from: finalCG, pixels: px)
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

try icns.write(to: URL(fileURLWithPath: outputICNS))
print("Packed icon PNG & ICNS successfully.")
