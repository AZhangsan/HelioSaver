import Foundation

func text(_ key: String) -> String {
    Bundle.main.localizedString(forKey: key, value: nil, table: nil)
}

struct GeneratorError: LocalizedError {
    let key: String
    init(_ key: String) { self.key = key }
    var errorDescription: String? { text(key) }
}
