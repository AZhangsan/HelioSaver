import Foundation
import CryptoKit
import ImageIO
import UniformTypeIdentifiers

func text(_ key: String) -> String {
    Bundle.main.localizedString(forKey: key, value: nil, table: nil)
}

struct GeneratorError: LocalizedError {
    let key: String
    init(_ key: String) { self.key = key }
    var errorDescription: String? { text(key) }
}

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

    // Match the centered aspect-fill crop used by the native saver.
    func writeThumbnails(to resources: URL) throws {
        let image = try frame(count == 1 ? 0 : 1, limit: 1024)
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

struct Generator {
    static let defaultOutput = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Downloads/HelioSaver", isDirectory: true)
    let image: URL
    let name: String
    let output: URL
    private let files = FileManager.default
    private let kit = Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/Kit")

    init(image: URL, name: String, output: URL) throws {
        let value = name.trimmingCharacters(in: .whitespacesAndNewlines).precomposedStringWithCanonicalMapping
        let forbidden = CharacterSet(charactersIn: "/\\:").union(.controlCharacters)
        guard (1...40).contains(value.unicodeScalars.count), !value.hasPrefix("."),
              !value.lowercased().hasSuffix(".saver"), value.rangeOfCharacter(from: forbidden) == nil
        else { throw GeneratorError("error.name") }
        self.image = image.resolvingSymlinksInPath()
        self.name = value
        self.output = output.resolvingSymlinksInPath()
    }

    // Keep identifiers compatible with savers made by the original command-line tool.
    private func identifier(for data: Data) -> String {
        let bytes = Data((name + "\0").utf8) + Data(SHA256.hash(data: data))
        return SHA256.hash(data: bytes).prefix(8).map { String(format: "%02x", $0) }.joined()
    }

    private func run(_ tool: URL, _ arguments: [String], failure: String) throws {
        let task = Process()
        task.executableURL = tool
        task.arguments = arguments
        task.standardOutput = FileHandle.nullDevice
        try task.run()
        task.waitUntilExit()
        guard task.terminationStatus == 0 else { throw GeneratorError(failure) }
    }

    private func sign(_ url: URL) throws {
        try run(URL(fileURLWithPath: "/usr/bin/codesign"),
                ["--force", "--sign", "-", "--timestamp=none", url.path], failure: "error.sign")
    }

    private func writeInfo(_ template: String, to contents: URL, domain: String,
                           extra: [String: Any] = [:]) throws {
        let data = try Data(contentsOf: kit.appendingPathComponent(template))
        guard var info = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else { throw GeneratorError("error.kit") }
        info["CFBundleIdentifier"] = domain
        info["CFBundleName"] = name
        info["CFBundleDisplayName"] = name
        info.merge(extra) { _, new in new }
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: contents.appendingPathComponent("Info.plist"))
    }

    private func copy(_ path: String, to url: URL) throws {
        try files.copyItem(at: kit.appendingPathComponent(path), to: url)
    }

    private func addDaylight(to contents: URL, image: URL, domain: String) throws {
        let calendar = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/HelioCalendar")
        let cache = contents.appendingPathComponent("Resources/Hangzhou.plist")
        try run(calendar, [image.path, cache.path], failure: "error.solar")
        try copy("libHelioSolar.dylib", to: contents.appendingPathComponent("Frameworks/libHelioSolar.dylib"))
        let app = contents.appendingPathComponent("Helpers/HelioLocation.app")
        let helper = app.appendingPathComponent("Contents")
        try files.createDirectory(at: helper.appendingPathComponent("MacOS"), withIntermediateDirectories: true)
        try copy("HelioLocation", to: helper.appendingPathComponent("MacOS/HelioLocation"))
        try copy("LocationStrings", to: helper.appendingPathComponent("Resources"))
        try writeInfo("LocationInfo.plist", to: helper, domain: domain + ".location")
        try sign(app)
    }

    func build(progress: (String) -> Void = { _ in }) throws -> URL {
        progress("status.prepare")
        guard image.pathExtension.lowercased() == "heic",
              (try? image.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
        else { throw GeneratorError("error.image") }
        let filename = name + ".saver"
        let target = output.appendingPathComponent(filename, isDirectory: true)
        for folder in [output, files.homeDirectoryForCurrentUser.appendingPathComponent("Library/Screen Savers"),
                       URL(fileURLWithPath: "/Library/Screen Savers")] {
            var entry = stat()
            if lstat(folder.appendingPathComponent(filename).path, &entry) == 0 {
                throw GeneratorError("error.exists")
            }
        }
        try files.createDirectory(at: output, withIntermediateDirectories: true)
        let work = output.appendingPathComponent(".heliosaver-" + UUID().uuidString, isDirectory: true)
        try files.createDirectory(at: work, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? files.removeItem(at: work) }
        let bundle = work.appendingPathComponent(filename)
        let contents = bundle.appendingPathComponent("Contents")
        let resources = contents.appendingPathComponent("Resources")
        let embedded = resources.appendingPathComponent("Wallpaper.heic")
        try files.createDirectory(at: contents.appendingPathComponent("MacOS"), withIntermediateDirectories: true)
        try files.createDirectory(at: contents.appendingPathComponent("Frameworks"), withIntermediateDirectories: false)
        // Package only the file bytes. Finder attributes are not part of the HEIC.
        try files.createDirectory(at: resources, withIntermediateDirectories: false)
        let snapshot = try Data(contentsOf: image, options: .mappedIfSafe)
        try snapshot.write(to: embedded)
        let saved = try Wallpaper(embedded)
        let count = saved.count
        if count > 1 {
            for lang in ["en.lproj", "zh-Hans.lproj"] {
                try copy("SaverStrings/" + lang, to: resources.appendingPathComponent(lang))
            }
        }
        let key = identifier(for: snapshot)
        let domain = "local.heliosaver." + key
        try writeInfo("SaverInfo.plist", to: contents, domain: domain,
                      extra: ["NSPrincipalClass": "HSWallpaper_" + key, "HSScenes": count])
        try copy("\(count)/HelioSaver", to: contents.appendingPathComponent("MacOS/HelioSaver"))
        try copy("\(count)/libHelioRenderer.dylib", to: contents.appendingPathComponent("Frameworks/libHelioRenderer.dylib"))
        for index in 0..<count {
            _ = try saved.frame(index, limit: 128)
        }
        try saved.writeThumbnails(to: resources)
        if count > 1 {
            progress("status.solar")
            try addDaylight(to: contents, image: embedded, domain: domain)
        }
        progress("status.sign")
        try sign(bundle)
        try run(URL(fileURLWithPath: "/usr/bin/codesign"), ["--verify", "--deep", "--strict", bundle.path],
                failure: "error.sign")
        // A concurrent export must never replace an existing saver, even an empty directory.
        guard renamex_np(bundle.path, target.path, UInt32(RENAME_EXCL)) == 0 else {
            if errno == EEXIST { throw GeneratorError("error.exists") }
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        return target
    }
}
