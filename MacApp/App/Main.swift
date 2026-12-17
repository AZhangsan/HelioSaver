import Foundation

@main
enum Main {
    @MainActor static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        guard args.first == "--build" else {
            HelioApp.main()
            return
        }
        if args.count == 2 && ["--help", "-h"].contains(args[1]) {
            print("HelioSaver.command <wallpaper.heic> <name> [output-folder]")
            return
        }
        guard (3...4).contains(args.count) else {
            writeError("HelioSaver.command <wallpaper.heic> <name> [output-folder]\n")
            exit(2)
        }
        func path(_ value: String) -> URL {
            URL(fileURLWithPath: (value as NSString).expandingTildeInPath).standardizedFileURL
        }
        do {
            let job = try Generator(image: path(args[1]), name: args[2],
                                    output: args.count == 4 ? path(args[3]) : Generator.defaultOutput)
            let result = try job.build { print(text($0)) }
            print(result.path)
        } catch {
            writeError("HelioSaver — \(error.localizedDescription)\n")
            exit(1)
        }
    }
}
