import Foundation

extension Generator {
    func run(_ tool: URL, _ arguments: [String], failure: String) throws {
        let task = Process()
        task.executableURL = tool
        task.arguments = arguments
        task.standardOutput = FileHandle.nullDevice
        try task.run()
        task.waitUntilExit()
        guard task.terminationReason == .exit, task.terminationStatus == 0 else { throw GeneratorError(failure) }
    }

    func sign(_ url: URL) throws {
        try run(URL(fileURLWithPath: "/usr/bin/codesign"),
                ["--force", "--sign", "-", "--timestamp=none", url.path], failure: "error.sign")
    }
}
