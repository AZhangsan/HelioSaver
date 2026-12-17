import AppKit
import ImageIO

@MainActor
enum SaverImage {
    // Full-size views share the current image. Closing the last view releases it.
    private static let images = NSMapTable<NSString, NSImage>.strongToWeakObjects()

    static func load(saver: Bundle, index: Int, limit: Int?) -> NSImage? {
        let key = "\(saver.bundleURL.path)#\(index)" as NSString
        if limit == nil, let shared = images.object(forKey: key) { return shared }
        guard let url = saver.url(forResource: "Wallpaper", withExtension: "heic"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              (0..<CGImageSourceGetCount(source)).contains(index) else { return nil }
        var image: CGImage?
        if let metadata = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any] {
            let side = max(metadata[kCGImagePropertyPixelWidth] as? Int ?? 0,
                           metadata[kCGImagePropertyPixelHeight] as? Int ?? 0)
            let orientation = metadata[kCGImagePropertyOrientation] as? Int ?? 1
            if side > 0 && (limit != nil || orientation > 1) {
                let options: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: min(side, limit ?? side)
                ]
                image = CGImageSourceCreateThumbnailAtIndex(source, index, options as CFDictionary)
            }
        }
        guard let pixels = image ?? CGImageSourceCreateImageAtIndex(source, index, nil) else { return nil }
        let result = NSImage(cgImage: pixels, size: NSSize(width: pixels.width, height: pixels.height))
        result.cacheMode = .never
        if limit == nil { images.setObject(result, forKey: key) }
        return result
    }
}
