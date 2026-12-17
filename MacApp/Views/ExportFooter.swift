import SwiftUI

struct ExportFooter: View {
    @ObservedObject var model: ExportModel

    var body: some View {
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
