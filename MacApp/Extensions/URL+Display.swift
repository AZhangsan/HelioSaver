import Foundation

extension URL {
    var displayPath: String { (path as NSString).abbreviatingWithTildeInPath }
}
