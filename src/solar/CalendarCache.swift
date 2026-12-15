import Foundation

// 系统框架无法加载时仍可按日照切换。缓存只含每天各切换点的秒数。
@main enum CacheBuilder {
    static func main() throws {
        let args = CommandLine.arguments
        guard let sun = SolarEngine(url: URL(fileURLWithPath: args[1])) else {
            fputs("无法读取日照信息。请选择日照壁纸。 Select a solar HEIC.\n", stderr); exit(2)
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let year = calendar.component(.year, from: Date())
        let start = calendar.date(from: DateComponents(year: year, month: 1, day: 1))!
        let end = calendar.date(from: DateComponents(year: year + 6, month: 1, day: 1))!
        var days = [String: [[NSNumber]]]()
        var midnight = start
        while midnight < end {
            let key = String(Int(midnight.timeIntervalSince1970))
            guard let changes = autoreleasepool(invoking: { sun.transitions(from: midnight) }) else {
                fputs("当前无法计算日照切换时间。 Could not compute the daylight schedule.\n", stderr); exit(2)
            }
            days[key] = changes
            midnight = midnight.addingTimeInterval(86400)
        }
        let data = try PropertyListSerialization.data(fromPropertyList: days, format: .binary, options: 0)
        try data.write(to: URL(fileURLWithPath: args[2]), options: .atomic)
        print("Hangzhou daylight fallback · \(year)–\(year + 5) · \(days.count) days")
    }
}
