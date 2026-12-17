import SwiftUI

struct ExportSettings: View {
    @ObservedObject var model: ExportModel

    var body: some View {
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
                Text(model.folder.displayPath)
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
}
