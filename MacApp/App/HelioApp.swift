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
        NSApp.activate()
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
