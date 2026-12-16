import AppKit
import UniformTypeIdentifiers

struct Preview {
    let file: URL
    let frames: [CGImage]
    let size: String

    init(_ url: URL) throws {
        let wallpaper = try Wallpaper(url)
        file = url
        size = wallpaper.size
        frames = try (0..<wallpaper.count).map { try wallpaper.frame($0, limit: 1100) }
    }
}

@MainActor
final class ExportModel: ObservableObject {
    static let examples = ["Sydney-Opera-House", "Leifeng-Pagoda", "Louvre-Pyramid"]
    @Published var preview: Preview?
    @Published var selected = 0
    @Published var name = "" { didSet { clearResult() } }
    @Published var folder = Generator.defaultOutput { didSet { clearResult() } }
    @Published var result: URL?
    @Published var problem: String?
    @Published var status: String?
    var exporting: Bool { status != nil && status != "status.read" }
    private var latest = UUID()

    private func clearResult() {
        result = nil
        problem = nil
    }

    func sample(_ key: String) {
        let path = Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/Examples/\(key).heic")
        load(path, suggestedName: text(key))
    }

    func chooseFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.heic]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url { load(url) }
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.directoryURL = folder
        panel.prompt = text("select")
        if panel.runModal() == .OK, let url = panel.url { folder = url }
    }

    func load(_ url: URL, suggestedName: String? = nil) {
        guard !exporting else { return }
        let request = UUID()
        latest = request
        status = "status.read"
        clearResult()
        Task {
            do {
                let next = try await Task.detached(priority: .userInitiated) { try Preview(url) }.value
                guard latest == request else { return }
                selected = next.frames.count == 5 ? 2 : 0
                preview = next
                name = suggestedName ?? String(url.deletingPathExtension().lastPathComponent.prefix(40))
            } catch {
                guard latest == request else { return }
                preview = nil
                name = ""
                problem = error.localizedDescription
            }
            status = nil
        }
    }

    func export() {
        guard let file = preview?.file, status == nil else { return }
        clearResult()
        status = "status.prepare"
        Task {
            defer { status = nil }
            do {
                let generator = try Generator(image: file, name: name, output: folder)
                result = try await Task.detached(priority: .userInitiated) {
                    try generator.build { stage in
                        DispatchQueue.main.async { [weak self] in
                            if self?.exporting == true { self?.status = stage }
                        }
                    }
                }.value
            } catch {
                problem = error.localizedDescription
            }
        }
    }

    func install(_ url: URL) {
        if !NSWorkspace.shared.open(url) { problem = text("error.install") }
    }
}
