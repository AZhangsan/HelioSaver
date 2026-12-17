import SwiftUI

struct PreviewArea: View {
    @ObservedObject var model: ExportModel
    let accent: Color

    var body: some View {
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
}
