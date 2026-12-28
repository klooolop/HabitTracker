import AppKit

let args = CommandLine.arguments
let inputs = args.dropFirst().map { $0 }
guard inputs.count >= 2, let out = inputs.last else {
    print("usage: contact_sheet <in1.png> <in2.png> ... <out.png>")
    exit(1)
}
let files = Array(inputs.dropLast())
let side = 512
let margin = 40
let labelH = 60

let imgs = files.map { NSImage(contentsOf: URL(fileURLWithPath: $0))! }
let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: files.count * side + (files.count + 1) * margin,
    pixelsHigh: side + labelH + margin * 2,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSGraphicsContext.current?.imageInterpolation = .high
NSColor.white.setFill()
NSRect(x: 0, y: 0, width: rep.pixelsWide, height: rep.pixelsHigh).fill()

for (i, img) in imgs.enumerated() {
    let x = margin + i * (side + margin)
    let y = margin + labelH
    let cell = NSRect(x: x, y: y, width: side, height: side)
    NSColor(calibratedWhite: 0.92, alpha: 1).setFill()
    cell.fill()
    img.draw(in: cell)
    let name = (files[i] as NSString).lastPathComponent.replacingOccurrences(of: ".png", with: "")
    let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 26, weight: .semibold),
        .foregroundColor: NSColor(calibratedWhite: 0.2, alpha: 1),
    ]
    let s = NSAttributedString(string: name, attributes: attrs)
    s.draw(at: NSPoint(x: x, y: side + labelH + margin - 4))
}
NSGraphicsContext.restoreGraphicsState()

let data = rep.representation(using: .png, properties: [:])!
try! data.write(to: URL(fileURLWithPath: out))
print("wrote \(out) \(rep.pixelsWide)x\(rep.pixelsHigh)")
