import AppKit

let args = CommandLine.arguments
guard args.count >= 2, let img = NSImage(contentsOf: URL(fileURLWithPath: args[1])) else {
    print("usage: ascii <in.svg|png> [width] [height]")
    exit(1)
}
let w = args.count > 2 ? Int(args[2])! : 120
let h = args.count > 3 ? Int(args[3])! : 64
let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSGraphicsContext.current?.imageInterpolation = .medium
img.draw(in: NSRect(x: 0, y: 0, width: w, height: h))
NSGraphicsContext.restoreGraphicsState()

var ruler = ""
for i in 0..<w {
    ruler += (i % 5 == 0) ? String(i / 5 % 10) : " "
}
print(ruler)
print("v".padding(toLength: w * 2, withPad: " ", startingAt: 0))
for y in 0..<h {
    var line = ""
    for x in 0..<w {
        let c = rep.colorAt(x: x, y: y)!
        let lum = 0.3 * c.redComponent + 0.6 * c.greenComponent + 0.1 * c.blueComponent
        let alpha = c.alphaComponent
        if alpha < 0.25 {
            line += "  "
        } else if lum < 0.55 {
            line += "##"
        } else {
            line += ".."
        }
    }
    print(line)
}
