import SwiftUI

struct HelioApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate

    var body: some Scene {
        Window("HelioSaver", id: "generator") {
            ExportView(model: delegate.model)
                .onAppear {
                    if delegate.model.preview == nil && delegate.model.status == nil {
                        delegate.model.sample(ExportModel.examples[0])
                    }
                }
                .onOpenURL { delegate.model.load($0) }
        }
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button(text("choose")) { delegate.model.chooseFile() }
                    .keyboardShortcut("o")
            }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = ExportModel()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard model.exporting else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = text("quit.title")
        alert.informativeText = text("quit.note")
        alert.addButton(withTitle: text("ok"))
        alert.runModal()
        NSApp.windows.first?.makeKeyAndOrderFront(nil)
        return .terminateCancel
    }
}

struct ExportView: View {
    @ObservedObject var model: ExportModel
    @State private var targeted = false
    private let accent = Color.indigo

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 4) {
                    Text(text("title")).font(.system(size: 21, weight: .semibold))
                    Text(text("drop")).foregroundStyle(.secondary)
                }
                Spacer()
                Menu(text("examples")) {
                    ForEach(ExportModel.examples, id: \.self) { key in
                        Button(text(key)) { model.sample(key) }
                    }
                }
                .fixedSize()
                Button { model.chooseFile() } label: {
                    Label(text("choose"), systemImage: "photo.badge.plus")
                }
                .buttonStyle(.bordered)
            }
            .controlSize(.large)
            .padding(.horizontal, 22).padding(.vertical, 17)
            .disabled(model.exporting)
            Divider()
            HStack(alignment: .top, spacing: 24) {
                previewArea.frame(width: 448, height: 342)
                Divider()
                settings.frame(width: 255, height: 342)
            }
            .fixedSize().padding(24)
            Divider()
            footer.padding(.horizontal, 24).frame(height: 72)
                .background(Color(nsColor: .controlBackgroundColor).opacity(0.45))
        }
        .fixedSize()
        .background(Color(nsColor: .windowBackgroundColor))
        .tint(accent)
        .overlay { if targeted { RoundedRectangle(cornerRadius: 10).strokeBorder(accent, lineWidth: 4) } }
        .dropDestination(for: URL.self) { urls, _ in
            guard !model.exporting, let file = urls.first else { return false }
            model.load(file)
            return true
        } isTargeted: { targeted = $0 }
    }

    @ViewBuilder private var previewArea: some View {
        if let preview = model.preview, preview.frames.indices.contains(model.selected) {
            VStack(alignment: .leading, spacing: 13) {
                Image(decorative: preview.frames[model.selected], scale: 1)
                    .resizable().scaledToFill().frame(width: 448, height: 252)
                    .clipped()
                    .overlay(alignment: .bottomLeading) {
                        HStack(spacing: 7) {
                            Text(preview.size)
                            Text("·")
                            Text(preview.frames.count == 1 ? text("still") :
                                    String(format: text("frames"), preview.frames.count))
                        }
                        .font(.system(size: 11, weight: .medium)).monospacedDigit()
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9).padding(.vertical, 5)
                        .background(.black.opacity(0.56), in: Capsule()).padding(12)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                if preview.frames.count > 1 {
                    HStack(spacing: 12) {
                        ForEach(preview.frames.indices, id: \.self) { index in
                            Button { model.selected = index } label: {
                                Image(decorative: preview.frames[index], scale: 1)
                                    .resizable().scaledToFill().frame(width: 80, height: 45)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                    .overlay {
                                        if model.selected == index {
                                            RoundedRectangle(cornerRadius: 8)
                                                .inset(by: -3).stroke(accent, lineWidth: 2)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(String(format: text("scene"), index + 1))
                        }
                    }
                }
                Label(preview.file.lastPathComponent, systemImage: "photo")
                    .lineLimit(1).truncationMode(.middle).font(.callout).foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
        } else {
            RoundedRectangle(cornerRadius: 13)
                .fill(Color.secondary.opacity(0.08))
                .overlay {
                    Button { model.chooseFile() } label: {
                        Label(text("choose"), systemImage: "photo.badge.plus")
                    }
                    .controlSize(.large)
                }
        }
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(text("settings")).font(.system(size: 17, weight: .semibold))
            Text(text("name")).fontWeight(.medium).padding(.top, 22)
            HStack {
                TextField(text("name"), text: $model.name)
                    .textFieldStyle(.roundedBorder).controlSize(.large)
                Text(".saver").foregroundStyle(.secondary)
            }.padding(.top, 7)
            HStack {
                Text(text("folder")).fontWeight(.medium)
                Spacer()
                Button(text("change")) { model.chooseFolder() }.buttonStyle(.link)
            }.padding(.top, 20)
            HStack(spacing: 7) {
                Image(systemName: "folder.fill").foregroundStyle(.blue)
                Text((model.folder.path as NSString).abbreviatingWithTildeInPath)
                    .lineLimit(1).truncationMode(.middle)
            }
            .help(model.folder.path)
            .padding(.top, 9)
            Divider().padding(.vertical, 20)
            let still = model.preview?.frames.count == 1
            Label(text(still ? "still.note" : "note"), systemImage: still ? "display" : "sun.horizon.fill")
                .font(.callout).foregroundStyle(.secondary)
                .lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 6)
            if let result = model.result {
                action("install", symbol: "arrow.down.app") { model.install(result) }
            } else {
                action("create", symbol: "sparkles.tv") { model.export() }
                    .disabled(model.preview == nil || model.name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }.disabled(model.status != nil)
    }

    private func action(_ key: String, symbol: String, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Label(text(key), systemImage: symbol).frame(maxWidth: .infinity).padding(.vertical, 4)
        }
        .buttonStyle(.borderedProminent).controlSize(.large).keyboardShortcut(.defaultAction)
    }

    private var footer: some View {
        HStack(spacing: 10) {
            if let status = model.status {
                ProgressView().controlSize(.small)
                Text(text(status))
            } else if let error = model.problem {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red).lineLimit(3).help(error)
            } else if let result = model.result {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).font(.title2)
                VStack(alignment: .leading, spacing: 3) {
                    Text(text("ready")).fontWeight(.medium)
                    Text(result.lastPathComponent).lineLimit(1).foregroundStyle(.secondary)
                }
            } else {
                Label(text("local"), systemImage: "lock.fill").foregroundStyle(.secondary)
            }
            Spacer()
            if let result = model.result {
                Button(text("reveal")) {
                    NSWorkspace.shared.activateFileViewerSelecting([result])
                }
                .controlSize(.large)
            }
        }
    }
}
