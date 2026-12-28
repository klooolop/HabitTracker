import AppKit

let args = CommandLine.arguments
guard args.count >= 2 else {
    print("usage: ref <char> [fontname]")
    exit(1)
}
let ch = args[1]
let fontName = args.count > 2 ? args[2] : "HiraginoSans-W3"
let w = 200, h = 100
let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSGraphicsContext.current?.imageInterpolation = .high
NSColor.white.setFill()
NSRect(x: 0, y: 0, width: w, height: h).fill()
NSColor.black.setFill()
let size = 0.92 * Double(w)
let font = NSFont(name: fontName, size: size) ?? NSFont.systemFont(ofSize: size)
let attrs: [NSAttributedString.Key: Any] = [
    .font: font,
    .foregroundColor: NSColor.black,
]
let str = NSAttributedString(string: ch, attributes: attrs)
let bounds = str.size()
let x = (CGFloat(w) - bounds.width) / 2
let y = (CGFloat(h) - bounds.height) / 2
str.draw(at: NSPoint(x: x, y: y))
NSGraphicsContext.restoreGraphicsState()

var ruler = ""
for i in 0..<w {
    ruler += (i % 5 == 0) ? String(i / 5 % 10) : " "
}
print(ruler)
print("v".padding(toLength: w * 2, withPad: " ", startingAt: 0))
for py in 0..<h {
    var line = ""
    for px in 0..<w {
        let c = rep.colorAt(x: px, y: py)!
        let lum = 0.3 * c.redComponent + 0.6 * c.greenComponent + 0.1 * c.blueComponent
        line += lum < 0.5 ? "##" : "  "
    }
    print(line)
}
