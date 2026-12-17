import Foundation
import ImageIO
import UniformTypeIdentifiers

struct Wallpaper {
    let source: CGImageSource
    let count: Int
    let size: String

    init(_ url: URL) throws {
        guard url.pathExtension.lowercased() == "heic",
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let type = CGImageSourceGetType(source) as String?,
              UTType(type)?.conforms(to: .heic) == true,
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let w = props[kCGImagePropertyPixelWidth] as? Int,
              let h = props[kCGImagePropertyPixelHeight] as? Int else { throw GeneratorError("error.image") }
        self.source = source
        size = "\(w) × \(h)"
        count = CGImageSourceGetCount(source)
        guard [1, 3, 5].contains(count) else { throw GeneratorError("error.count") }
    }

    func frame(_ index: Int, limit: Int) throws -> CGImage {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: limit,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, index, options as CFDictionary)
        else { throw GeneratorError("error.image") }
        return image
    }

    func validateAndWriteThumbnails(to resources: URL) throws {
        let cover = count == 1 ? 0 : 1
        // Decoding the cover at preview size also validates that frame.
        for index in 0..<count where index != cover {
            _ = try frame(index, limit: 128)
        }
        let image = try frame(cover, limit: 1024)
        for scale in [1, 2] {
            let w = 90 * scale, h = 58 * scale
            let factor = max(CGFloat(w) / CGFloat(image.width), CGFloat(h) / CGFloat(image.height))
            let iw = CGFloat(image.width) * factor, ih = CGFloat(image.height) * factor
            let file = resources.appendingPathComponent(scale == 1 ? "Thumbnail.png" : "Thumbnail@2x.png")
            guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue),
                  let dest = CGImageDestinationCreateWithURL(file as CFURL, UTType.png.identifier as CFString, 1, nil)
            else { throw GeneratorError("error.image") }
            ctx.interpolationQuality = .high
            ctx.draw(image, in: CGRect(x: (CGFloat(w)-iw)/2, y: (CGFloat(h)-ih)/2, width: iw, height: ih))
            guard let thumb = ctx.makeImage() else { throw GeneratorError("error.image") }
            CGImageDestinationAddImage(dest, thumb, nil)
            guard CGImageDestinationFinalize(dest) else { throw GeneratorError("error.image") }
        }
    }
}
