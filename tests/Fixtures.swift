import Foundation
import ImageIO
import CoreGraphics

let output = URL(fileURLWithPath: CommandLine.arguments[1])
let context = CGContext(data: nil, width: 128, height: 96, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
for count in [1, 2, 3] {
    let url = output.appendingPathComponent("frame \(count).HEIC")
    let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.heic" as CFString, count, nil)!
    for index in 0..<count {
        context.setFillColor(red: 0.8, green: CGFloat(index)/3, blue: 0.25, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 128, height: 96))
        CGImageDestinationAddImage(dest, context.makeImage()!, nil)
    }
    precondition(CGImageDestinationFinalize(dest))
}
