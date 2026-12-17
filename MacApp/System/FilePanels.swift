import AppKit
import UniformTypeIdentifiers

@MainActor
enum FilePanels {
    static let finderIcon = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.finder")
        .map { NSWorkspace.shared.icon(forFile: $0.path) }

    /// 首次使用或导出文件已移走时，准备好输出目录，让访达直接打开它。
    nonisolated static func finderSelection(for result: URL?, in folder: URL) async throws -> URL? {
        let files = FileManager.default
        if let result, files.fileExists(atPath: result.path) { return result }
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        return nil
    }

    static func chooseFile() -> URL? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.heic]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        return panel.runModal() == .OK ? panel.url : nil
    }

    static func chooseFolder(startingAt folder: URL) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.directoryURL = folder
        panel.prompt = text("select")
        return panel.runModal() == .OK ? panel.url : nil
    }
}
