// Draws the temporary input mode icons "V" (Lynk – Tiếng Việt) and "E" (Lynk – Tiếng Anh, D2)
// for the input source menu: monochrome template images, a filled rounded
// badge with the letter cut out
// (docs/internal/Brand.md, "Biểu tượng thanh menu"). Letters are stroked paths, not a font, so
// no font license is involved.
//
// The same image is drawn, tinted white, inside the blue ⌃Space indicator under the
// caret; that only works when the input mode declares TISIconIsTemplate (Info.plist).
// The system cannot draw a text label ("A") for us.
//
// TODO: replace with the official identity files (Brand.md "File cần xuất").
//
// Usage: scripts/assets/make-mode-icons.sh (wraps this script and tiffutil).
//        The tool (lynkkey_swift_tool, scripts/lib/swift-tool.sh): make-mode-icons <output-dir>  → V.png, V@2x.png, E.png, E@2x.png

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let args = CommandLine.arguments
guard args.count == 2 else {
    FileHandle.standardError.write(Data("usage: MakeModeIcons.swift <output-dir>\n".utf8))
    exit(2)
}
let outDir = URL(fileURLWithPath: args[1], isDirectory: true)

/// Canvas in points: the system's "A" badge of U.S. is 22 × 16 pt on the menu bar
/// (docs/internal/Brand.md, "Biểu tượng thanh menu"), so the icon uses the same canvas.
let canvasWidth = 22
let canvasHeight = 16

/// Draws in a 22×16 pt space, origin bottom-left: a filled rounded badge with the letter
/// cut out, the same shape and size the system uses for its own input sources (the "A"
/// of U.S.), so the template image reads like them in light and dark menu bars.
func draw(_ letter: Character, in ctx: CGContext) {
    ctx.setFillColor(CGColor(gray: 0, alpha: 1))
    ctx.addPath(
        CGPath(
            roundedRect: CGRect(x: 0.5, y: 0.5, width: 21, height: 15),
            cornerWidth: 4, cornerHeight: 4, transform: nil))
    ctx.fillPath()

    // The letter is erased from the badge (transparent), not drawn on top of it. It is a
    // filled outline, not a stroke, so its box is exact: 9 × 8.5 pt centred in the badge,
    // the size of the system's "A" (docs/internal/Brand.md).
    ctx.setBlendMode(.clear)
    ctx.setFillColor(CGColor(gray: 0, alpha: 1))
    let path = CGMutablePath()
    switch letter {
    case "V":
        path.addLines(between: [
            CGPoint(x: 6.5, y: 12.25), CGPoint(x: 8.3, y: 12.25),  // left arm, top
            CGPoint(x: 11.0, y: 5.875),  // inner apex
            CGPoint(x: 13.7, y: 12.25), CGPoint(x: 15.5, y: 12.25),  // right arm, top
            CGPoint(x: 11.9, y: 3.75), CGPoint(x: 10.1, y: 3.75),  // flat base
        ])
        path.closeSubpath()
    case "E":
        path.addRect(CGRect(x: 7.75, y: 3.75, width: 1.6, height: 8.5))
        for y in [3.75, 7.25, 10.75] {
            path.addRect(CGRect(x: 7.75, y: y, width: 6.5, height: 1.5))
        }
    default:
        fatalError("unknown letter")
    }
    ctx.addPath(path)
    ctx.fillPath()
}

func writePNG(_ letter: Character, scale: Int, name: String) throws {
    guard
        let ctx = CGContext(
            data: nil, width: canvasWidth * scale, height: canvasHeight * scale,
            bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else {
        throw NSError(domain: "icons", code: 1)
    }
    ctx.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
    draw(letter, in: ctx)
    guard let image = ctx.makeImage(),
        let dest = CGImageDestinationCreateWithURL(
            outDir.appendingPathComponent(name) as CFURL,
            UTType.png.identifier as CFString, 1, nil)
    else {
        throw NSError(domain: "icons", code: 2)
    }
    let dpi = 72 * scale
    CGImageDestinationAddImage(
        dest, image,
        [kCGImagePropertyDPIWidth: dpi, kCGImagePropertyDPIHeight: dpi] as CFDictionary)
    guard CGImageDestinationFinalize(dest) else { throw NSError(domain: "icons", code: 3) }
}

for letter: Character in ["V", "E"] {
    try writePNG(letter, scale: 1, name: "\(letter).png")
    try writePNG(letter, scale: 2, name: "\(letter)@2x.png")
}
