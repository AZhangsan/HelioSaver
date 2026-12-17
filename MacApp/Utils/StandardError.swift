import Foundation

func writeError(_ message: String) {
    FileHandle.standardError.write(Data(message.utf8))
}
