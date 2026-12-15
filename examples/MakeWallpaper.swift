// Generate original test fixtures. No photos, network or location permissions are needed.
// 生成原创测试图。无需照片、网络或定位权限。
import Foundation
import CoreGraphics
import ImageIO

func color(_ hex: Int) -> CGColor {
    let components = [16, 8, 0].map { CGFloat((hex >> $0) & 255) / 255 }
    return CGColor(red: components[0], green: components[1], blue: components[2], alpha: 1)
}

func scene(_ index: Int) -> CGImage {
    // Sky, horizon, sun, distant ridge, foreground.
    let palette = [
        [0x2C6290, 0xFFC88F, 0xFFF1AD, 0x706879, 0x263D54],
        [0x145F99, 0x9CE5E7, 0xFFEDAB, 0x2A91A1, 0x154164],
        [0x081631, 0x684E84, 0xEFEEFF, 0x313766, 0x0C193F]
    ][index].map(color)
    let space = CGColorSpaceCreateDeviceRGB()
    let context = CGContext(data: nil, width: 1920, height: 1080, bitsPerComponent: 8,
                            bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    let gradient = CGGradient(colorsSpace: space, colors: [palette[1], palette[0]] as CFArray, locations: nil)!
    context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 250),
                               end: CGPoint(x: 0, y: 1080), options: .drawsBeforeStartLocation)
    context.setFillColor(palette[2])
    if index == 2 {
        for i in 0..<85 {
            let side = i % 3 + 1
            context.fillEllipse(in: CGRect(x: i*373%1920, y: 475+i*773%605, width: side, height: side))
        }
    }
    context.fillEllipse(in: CGRect(x: [505, 850, 1280][index], y: [415, 720, 610][index],
                                   width: 180, height: 180))
    for layer in 0...1 {
        context.setFillColor(palette[3 + layer])
        context.move(to: .zero)
        for x in stride(from: 0, through: 1920, by: 4) {
            let t = Double(x) / 1920
            let height = 360.0 - 171.0 * Double(layer)
                + 95 * cos(t * 8 + Double(layer) * 3) + 30 * sin(t * 15)
            context.addLine(to: CGPoint(x: Double(x), y: height))
        }
        context.addLine(to: CGPoint(x: 1920, y: 0))
        context.closePath()
        context.fillPath()
    }
    return context.makeImage()!
}

func solarMetadata() throws -> CGImageMetadata {
    // Samples around the sun's path. Each maps altitude and azimuth to a frame index.
    let points: [[String: Any]] = [
        (0, -4, 86), (0, 5, 95), (1, 24, 120), (1, 58, 180),
        (1, 24, 238), (0, 5, 265), (0, -4, 275), (2, -12, 297),
        (2, -40, 0), (2, -12, 62)
    ].map { ["i": $0.0, "a": Double($0.1), "z": Double($0.2)] }
    let model: [String: Any] = ["si": points, "ap": ["l": 1, "d": 2]]
    let encoded = try PropertyListSerialization.data(fromPropertyList: model, format: .binary, options: 0)
    let metadata = CGImageMetadataCreateMutable()
    let namespace = "http://ns.apple.com/namespace/1.0/" as CFString
    let prefix = "apple_desktop" as CFString
    guard CGImageMetadataRegisterNamespaceForPrefix(metadata, namespace, prefix, nil),
          CGImageMetadataSetValueWithPath(metadata, nil, "apple_desktop:solar" as CFString,
                                          encoded.base64EncodedString() as CFString) else {
        throw CocoaError(.fileWriteUnknown)
    }
    return metadata
}

let folder = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "build/examples",
                 isDirectory: true)
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for (name, frames) in [("Ridge", [1]), ("Ridge Solar", [0, 1, 2])] {
    let output = folder.appendingPathComponent(name + ".heic")
    guard !FileManager.default.fileExists(atPath: output.path),
          let destination = CGImageDestinationCreateWithURL(output as CFURL, "public.heic" as CFString,
                                                             frames.count, nil) else {
        print("Choose an empty output directory. Cannot create \(output.path)")
        exit(1)
    }
    for (position, index) in frames.enumerated() {
        if frames.count > 1 && position == 0 {
            CGImageDestinationAddImageAndMetadata(destination, scene(index), try solarMetadata(), nil)
        } else {
            CGImageDestinationAddImage(destination, scene(index), nil)
        }
    }
    guard CGImageDestinationFinalize(destination) else {
        print("HEIC encoding failed for \(name)")
        exit(1)
    }
    print(output.path)
}
