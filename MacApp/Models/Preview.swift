import Foundation
import CoreGraphics

struct Preview: Sendable {
    let file: URL
    let frames: [CGImage]
    let size: String

    init(_ url: URL) throws {
        try Task.checkCancellation()
        let wallpaper = try Wallpaper(url)
        file = url
        size = wallpaper.size
        frames = try (0..<wallpaper.count).map { index in
            try Task.checkCancellation()
            return try wallpaper.frame(index, limit: 1100)
        }
    }
}
