import CryptoKit
import Foundation

struct Generator: Sendable {
    static let defaultOutput = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Downloads/HelioSaver", isDirectory: true)
    let image: URL
    let name: String
    let output: URL
    private var files: FileManager { .default }
    let kit = Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/Kit")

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
        try copy("SaverEntry", to: contents.appendingPathComponent("MacOS/HelioSaver"))
        try copy("libHelioRenderer.dylib", to: contents.appendingPathComponent("Frameworks/libHelioRenderer.dylib"))
        try saved.validateAndWriteThumbnails(to: resources)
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
