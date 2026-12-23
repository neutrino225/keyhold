// Draws the 1024 px app icon. Usage: swift make_icon.swift <output.png>
import AppKit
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

/// Fills an SF Symbol, centred on `center`, in a single colour.
func symbol(_ name: String, pointSize: CGFloat, weight: NSFont.Weight, center: CGPoint, _ tint: CGColor) {
    let configuration = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
    guard
        let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration)
    else { fatalError("missing symbol \(name)") }
    var rect = CGRect(
        x: center.x - image.size.width / 2, y: center.y - image.size.height / 2,
        width: image.size.width, height: image.size.height
    )
    guard let mask = image.cgImage(forProposedRect: &rect, context: nil, hints: nil) else {
        fatalError("could not rasterise \(name)")
    }
    context.saveGState()
    context.clip(to: rect, mask: mask)
    context.setFillColor(tint)
    context.fill(rect)
    context.restoreGState()
}

let iris = color(0.345, 0.337, 0.839)

// The standard macOS icon grid: an 824 pt rounded square with a soft shadow.
let tile = rounded(CGRect(x: 100, y: 100, width: 824, height: 824), 186)
context.saveGState()
context.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: color(0.1, 0.1, 0.35, 0.3))
fill(tile, iris)
context.restoreGState()
gradientFill(tile, top: color(0.66, 0.68, 1.0), bottom: iris)

// One ⌘ keycap: a lavender edge with a white top face.
let face = CGRect(x: 302, y: 322, width: 420, height: 420)
context.saveGState()
context.setShadow(offset: CGSize(width: 0, height: -20), blur: 44, color: color(0.12, 0.1, 0.4, 0.35))
fill(rounded(face.offsetBy(dx: 0, dy: -34), 104), color(0.80, 0.81, 0.98))
context.restoreGState()
fill(rounded(face, 104), color(1, 1, 1))
symbol("command", pointSize: 210, weight: .semibold, center: CGPoint(x: face.midX, y: face.midY), iris)

// Two sparkles: it's clean.
symbol("sparkle", pointSize: 120, weight: .bold, center: CGPoint(x: 792, y: 790), color(1, 1, 1))
symbol("sparkle", pointSize: 56, weight: .bold, center: CGPoint(x: 236, y: 276), color(1, 1, 1, 0.9))

guard
    let image = context.makeImage(),
    let destination = CGImageDestinationCreateWithURL(output as CFURL, UTType.png.identifier as CFString, 1, nil)
else { fatalError("could not encode the icon") }
CGImageDestinationAddImage(destination, image, nil)
guard CGImageDestinationFinalize(destination) else { fatalError("could not write the icon") }
