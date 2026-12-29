import AppKit

// 用原生矢量路径生成各分辨率的镜头图标。
let folder = URL(fileURLWithPath: ".build/CamBar.iconset")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
func color(_ rgb: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(rgb >> 16) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
            blue: CGFloat(rgb & 255) / 255, alpha: 1)
}
func fill(_ path: NSBezierPath, _ top: Int, _ bottom: Int) {
    NSGradient(starting: color(top), ending: color(bottom))!.draw(in: path, angle: -90)
}
func circle(_ size: CGFloat, _ x: CGFloat = 512, _ y: CGFloat = 512) -> NSBezierPath {
    NSBezierPath(ovalIn: NSRect(x: x-size/2, y: y-size/2, width: size, height: size))
}
for side in [16, 32, 128, 256, 512] {
    for scale in 1...2 {
        let n = side * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let factor = CGFloat(n) / 1024
        NSGraphicsContext.current!.cgContext.scaleBy(x: factor, y: factor)
        let box = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 189, yRadius: 189)
        fill(box, 0x294963, 0x0c1527)
        fill(circle(584), 0x85fce4, 0x218be6)
        fill(circle(518), 0x0a172a, 0x213551)
        fill(circle(409), 0x385b87, 0x081427)
        fill(circle(310), 0x080e21, 0x186177)
        fill(circle(202), 0x0d2441, 0x040c19)
        fill(circle(91, 410, 624), 0xfaffff, 0x70cced)
        fill(circle(44, 578, 451), 0x38e9ee, 0x2877cb)
        fill(circle(66, 807, 803), 0x8effd8, 0x24cf94)
        NSGraphicsContext.restoreGraphicsState()
        let name = "icon_\(side)x\(side)" + (scale == 2 ? "@2x" : "") + ".png"
        try rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
    }
}
