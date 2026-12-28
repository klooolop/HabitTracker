import AppKit
import CoreGraphics
import CoreText

let size = 1024
let outputPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "AppIcon.png"

guard
    let context = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )
else {
    FileHandle.standardError.write("No graphics context\n".data(using: .utf8)!)
    exit(1)
}

let canvas = CGFloat(size)

// Deep indigo -> near-black gradient background
let colors = [
    NSColor(calibratedRed: 0.18, green: 0.10, blue: 0.34, alpha: 1.0).cgColor,
    NSColor(calibratedRed: 0.03, green: 0.02, blue: 0.08, alpha: 1.0).cgColor
] as CFArray

let gradient = CGGradient(
    colorsSpace: CGColorSpaceCreateDeviceRGB(),
    colors: colors,
    locations: [0.0, 1.0]
)!

context.drawLinearGradient(
    gradient,
    start: CGPoint(x: 0, y: size),
    end: CGPoint(x: size, y: 0),
    options: []
)

// Rising sun circle (top right, subtle)
let sunRect = CGRect(x: canvas * 0.60, y: canvas * 0.60, width: canvas * 0.22, height: canvas * 0.22)
context.setFillColor(NSColor(calibratedRed: 0.92, green: 0.16, blue: 0.20, alpha: 0.85).cgColor)
context.fillEllipse(in: sunRect)

// Soft radial glow behind the kanji
let glowColors = [
    NSColor(calibratedRed: 0.92, green: 0.16, blue: 0.20, alpha: 0.28).cgColor,
    NSColor(calibratedRed: 0.92, green: 0.16, blue: 0.20, alpha: 0.0).cgColor
] as CFArray
if let glow = CGGradient(
    colorsSpace: CGColorSpaceCreateDeviceRGB(),
    colors: glowColors,
    locations: [0.0, 1.0]
) {
    let center = CGPoint(x: canvas * 0.5, y: canvas * 0.52)
    context.drawRadialGradient(
        glow,
        startCenter: center,
        startRadius: 0,
        endCenter: center,
        endRadius: canvas * 0.55,
        options: []
    )
}

// Kanji: 継続 (keizoku — persistence)
let fontSize: CGFloat = 380
let font = CTFontCreateWithName("Hiragino Mincho ProN" as CFString, fontSize, nil)
let attrs: [NSAttributedString.Key: Any] = [
    .font: font,
    .foregroundColor: NSColor.white.cgColor
]
let kanji = NSAttributedString(string: "継続", attributes: attrs)
let line = CTLineCreateWithAttributedString(kanji)
let bounds = CTLineGetBoundsWithOptions(line, [.useOpticalBounds])

let textX = (canvas - bounds.width) / 2 - bounds.minX
let textY = (canvas - bounds.height) / 2 - bounds.minY - 10

context.textPosition = CGPoint(x: textX, y: textY)
CTLineDraw(line, context)

// Thin red border frame
context.setStrokeColor(NSColor(calibratedRed: 0.92, green: 0.16, blue: 0.20, alpha: 0.9).cgColor)
context.setLineWidth(10)
context.stroke(CGRect(x: 26, y: 26, width: canvas - 52, height: canvas - 52))

guard let cgImage = context.makeImage() else {
    FileHandle.standardError.write("Failed to make image\n".data(using: .utf8)!)
    exit(1)
}

let rep = NSBitmapImageRep(cgImage: cgImage)
guard let png = rep.representation(using: .png, properties: [:]) else {
    FileHandle.standardError.write("Failed to encode PNG\n".data(using: .utf8)!)
    exit(1)
}

try! png.write(to: URL(fileURLWithPath: outputPath))
print("Wrote \(outputPath)")
