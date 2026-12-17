import ScreenSaver

struct SaverPreferences {
    // Existing .saver bundles use 1...5 for a fixed frame.
    static let local = 0
    static let manual = 6
    static let hangzhou = 7

    private let defaults: UserDefaults?
    let notification: Notification.Name
    let count: Int

    init(saver: Bundle, count: Int) {
        self.count = count
        let domain = saver.bundleIdentifier ?? saver.bundleURL.lastPathComponent
        defaults = ScreenSaverDefaults(forModuleWithName: domain)
        notification = Notification.Name(domain + ".optionsChanged")
    }

    var defaultMinutes: [Int] { count == 3 ? [360, 900, 1080] : [360, 480, 990, 1080, 1140] }

    var mode: Int {
        let value = defaults?.integer(forKey: "Mode") ?? Self.local
        return (0...count).contains(value) || value == Self.manual || value == Self.hangzhou ? value : Self.local
    }

    var centered: Bool { !(defaults?.bool(forKey: "LeftBias") ?? false) }

    var minutes: [Int] {
        guard let times = defaults?.array(forKey: "Minutes") as? [Int], valid(times) else { return defaultMinutes }
        return times
    }

    func valid(_ times: [Int]) -> Bool {
        times.count == count && times.allSatisfy { (0..<1440).contains($0) } &&
            zip(times, times.dropFirst()).allSatisfy { $0 < $1 }
    }

    func synchronize() { defaults?.synchronize() }

    func save(mode: Int, minutes: [Int], centered: Bool) {
        if valid(minutes) { defaults?.set(minutes, forKey: "Minutes") }
        defaults?.set(!centered, forKey: "LeftBias")
        defaults?.set(mode, forKey: "Mode")
        synchronize()
        NotificationCenter.default.post(name: notification, object: nil)
    }
}
