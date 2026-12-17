import SwiftUI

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
                PreviewArea(model: model, accent: accent).frame(width: 448, height: 342)
                Divider()
                ExportSettings(model: model).frame(width: 255, height: 342)
            }
            .fixedSize().padding(24)
            Divider()
            ExportFooter(model: model).padding(.horizontal, 24).frame(height: 72)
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
}
