import AppKit

let args = CommandLine.arguments
guard args.count >= 3, let size = Int(args.count > 3 ? args[3] : "1024") else {
    print("usage: svg2png <in.svg> <out.png> [size]")
    exit(1)
}
guard let img = NSImage(contentsOf: URL(fileURLWithPath: args[1])) else {
    print("failed to load \(args[1])")
    exit(1)
}
let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSGraphicsContext.current?.imageInterpolation = .high
img.draw(in: NSRect(x: 0, y: 0, width: size, height: size))
NSGraphicsContext.restoreGraphicsState()
guard let png = rep.representation(using: .png, properties: [:]) else {
    print("png encode failed")
    exit(1)
}
try! png.write(to: URL(fileURLWithPath: args[2]))
print("wrote \(args[2]) \(size)x\(size)")
