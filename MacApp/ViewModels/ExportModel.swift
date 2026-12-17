import AppKit
import Combine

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
    private var previewTask: Task<Preview, Error>?

    private func clearResult() {
        result = nil
        problem = nil
    }

    func sample(_ key: String) {
        let path = Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/Examples/\(key).heic")
        load(path, suggestedName: text(key))
    }

    func chooseFile() {
        if let url = FilePanels.chooseFile() { load(url) }
    }

    func chooseFolder() {
        if let url = FilePanels.chooseFolder(startingAt: folder) { folder = url }
    }

    func showInFinder() {
        Task { [folder, result] in
            do {
                let selection = try await FilePanels.finderSelection(for: result, in: folder)
                guard self.folder == folder, self.result == result else { return }
                if result != nil && selection == nil { self.result = nil }
                if !NSWorkspace.shared.selectFile(selection?.path, inFileViewerRootedAtPath: folder.path) {
                    problem = text("error.reveal")
                }
            } catch {
                problem = error.localizedDescription
            }
        }
    }

    func load(_ url: URL, suggestedName: String? = nil) {
        guard !exporting else { return }
        previewTask?.cancel()
        let task = Task.detached(priority: .userInitiated) { try Preview(url) }
        previewTask = task
        status = "status.read"
        clearResult()
        Task {
            do {
                let next = try await task.value
                guard !task.isCancelled else { return }
                selected = next.frames.count == 5 ? 2 : 0
                preview = next
                name = suggestedName ?? String(url.deletingPathExtension().lastPathComponent.prefix(40))
            } catch {
                guard !task.isCancelled else { return }
                preview = nil
                name = ""
                problem = error.localizedDescription
            }
            previewTask = nil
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
