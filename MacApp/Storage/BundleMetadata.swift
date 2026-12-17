import Foundation

extension Generator {
    func writeInfo(_ template: String, to contents: URL, domain: String,
                   extra: [String: Any] = [:]) throws {
        let data = try Data(contentsOf: kit.appendingPathComponent(template))
        guard var info = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else { throw GeneratorError("error.kit") }
        info["CFBundleIdentifier"] = domain
        info["CFBundleName"] = name
        info["CFBundleDisplayName"] = name
        info.merge(extra) { _, new in new }
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: contents.appendingPathComponent("Info.plist"))
    }
}
