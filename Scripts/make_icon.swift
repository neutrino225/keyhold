// Draws the 1024 px app icon. Usage: swift make_icon.swift <output.png>
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

guard CommandLine.arguments.count == 2 else { fatalError("usage: make_icon.swift <output.png>") }
let output = URL(fileURLWithPath: CommandLine.arguments[1])

guard
    let space = CGColorSpace(name: CGColorSpace.sRGB),
    let context = CGContext(
        data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
        space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )
else { fatalError("could not create a drawing context") }

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: r, green: g, blue: b, alpha: a)
}

func rounded(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func fill(_ path: CGPath, _ fillColor: CGColor) {
    context.addPath(path)
    context.setFillColor(fillColor)
    context.fillPath()
}

func gradientFill(_ path: CGPath, top: CGColor, bottom: CGColor) {
    let box = path.boundingBox
    guard let gradient = CGGradient(colorsSpace: space, colors: [top, bottom] as CFArray, locations: nil)
    else { fatalError("could not create a gradient") }
    context.saveGState()
    context.addPath(path)
    context.clip()
    context.drawLinearGradient(
        gradient,
        start: CGPoint(x: box.midX, y: box.maxY),
        end: CGPoint(x: box.midX, y: box.minY),
        options: []
    )
    context.restoreGState()
}

// The standard macOS icon grid: an 824 pt rounded square with a soft shadow.
let tile = rounded(CGRect(x: 100, y: 100, width: 824, height: 824), 186)
context.saveGState()
context.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: color(0, 0, 0, 0.3))
fill(tile, color(0.1, 0.4, 0.7))
context.restoreGState()
gradientFill(tile, top: color(0.30, 0.80, 0.92), bottom: color(0.16, 0.27, 0.72))

// Keyboard body.
let body = CGRect(x: 192, y: 322, width: 640, height: 380)
context.saveGState()
context.setShadow(offset: CGSize(width: 0, height: -18), blur: 36, color: color(0, 0.05, 0.25, 0.35))
fill(rounded(body, 56), color(1, 1, 1))
context.restoreGState()

// Three rows of keys, then ⌘ keys either side of the space bar.
let keyColor = color(0.19, 0.33, 0.68, 0.85)
let accentKey = color(0.13, 0.62, 0.82)
let gap: CGFloat = 18
let keyHeight: CGFloat = 66
let inner = body.insetBy(dx: 38, dy: 32)
for (row, count) in [8, 7, 6].enumerated() {
    let width = (inner.width - gap * CGFloat(count - 1)) / CGFloat(count)
    let y = inner.maxY - keyHeight - CGFloat(row) * (keyHeight + gap)
    for index in 0..<count {
        let x = inner.minX + CGFloat(index) * (width + gap)
        fill(rounded(CGRect(x: x, y: y, width: width, height: keyHeight), 16), keyColor)
    }
}
let commandWidth: CGFloat = 112
let spaceWidth = inner.width - 2 * (commandWidth + gap)
for (x, width, tint) in [
    (inner.minX, commandWidth, accentKey),
    (inner.minX + commandWidth + gap, spaceWidth, keyColor),
    (inner.maxX - commandWidth, commandWidth, accentKey),
] {
    fill(rounded(CGRect(x: x, y: inner.minY, width: width, height: keyHeight), 16), tint)
}

// Lock badge, lower right.
let center = CGPoint(x: 742, y: 318)
let badge = CGPath(ellipseIn: CGRect(x: center.x - 134, y: center.y - 134, width: 268, height: 268), transform: nil)
context.saveGState()
context.setShadow(offset: CGSize(width: 0, height: -12), blur: 30, color: color(0, 0.03, 0.2, 0.45))
fill(badge, color(1, 0.62, 0.15))
context.restoreGState()
gradientFill(badge, top: color(1.0, 0.76, 0.26), bottom: color(0.96, 0.49, 0.10))

context.setStrokeColor(color(1, 1, 1))
context.setLineWidth(24)
context.setLineCap(.round)
context.move(to: CGPoint(x: center.x - 44, y: center.y + 4))
context.addLine(to: CGPoint(x: center.x - 44, y: center.y + 32))
context.addArc(center: CGPoint(x: center.x, y: center.y + 32), radius: 44, startAngle: .pi, endAngle: 0, clockwise: true)
context.addLine(to: CGPoint(x: center.x + 44, y: center.y + 4))
context.strokePath()
fill(rounded(CGRect(x: center.x - 70, y: center.y - 74, width: 140, height: 102), 24), color(1, 1, 1))

guard
    let image = context.makeImage(),
    let destination = CGImageDestinationCreateWithURL(output as CFURL, UTType.png.identifier as CFString, 1, nil)
else { fatalError("could not encode the icon") }
CGImageDestinationAddImage(destination, image, nil)
guard CGImageDestinationFinalize(destination) else { fatalError("could not write the icon") }
