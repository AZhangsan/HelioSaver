import AppKit
import os

@MainActor
final class LocalDaylight {
    private static var launchTimes: [URL: Date] = [:]
    private let saver: Bundle
    private let count: Int
    private let file: URL?
    private var lastRead: Date?
    private var schedule: LocationSchedule?
    private var events = [[Int]]()

    var state: LocationSchedule.State { schedule?.state ?? .pending }
    var updated: Date? { schedule?.updated }

    init(saver: Bundle, count: Int) {
        self.saver = saver
        self.count = count
        file = LocationSchedule.file(for: saver)
        read(force: true)
    }

    func read(force: Bool = false) {
        let elapsed = abs(Self.launchTimes[saver.bundleURL]?.timeIntervalSinceNow ?? .infinity)
        if !force, let lastRead, abs(lastRead.timeIntervalSinceNow) < (elapsed < 125 ? 0.8 : 15) { return }
        lastRead = Date()
        schedule = LocationSchedule.read(file)
        events = schedule?.validEvents(count: count) ?? []
    }

    func refresh(interactive: Bool) {
        read(force: true)
        if !interactive {
            guard state != .pending else { return }
            // Both displays request the same schedule when the saver starts.
            if let last = Self.launchTimes[saver.bundleURL], abs(last.timeIntervalSinceNow) < 60 { return }
            if let check = schedule?.checked, abs(check.timeIntervalSinceNow) < (state == .ready ? 120 : 30) {
                return
            }
        }
        let helper = saver.bundleURL.appendingPathComponent("Contents/Helpers/HelioLocation.app")
        let config = NSWorkspace.OpenConfiguration()
        config.activates = interactive
        config.addsToRecentItems = false
        config.promptsUserIfNeeded = interactive
        config.arguments = [interactive ? "--authorize" : "--refresh"]
        Self.launchTimes[saver.bundleURL] = Date()
        NSWorkspace.shared.openApplication(at: helper, configuration: config) { _, error in
            if let error { Logger().error("HelioLocation launch failed \((error as NSError).code)") }
        }
    }

    func scene(at date: Date) -> Int? {
        guard schedule?.isCurrent(at: date) == true else { return nil }
        return events.last { Double($0[0]) <= date.timeIntervalSince1970 }?[1]
    }

    func transitions(on date: Date) -> [[Int]] {
        let calendar = Calendar.autoupdatingCurrent
        var labels = Array(repeating: [Int](), count: count)
        // The first entry describes the start of the window, not a transition.
        for event in events.dropFirst() {
            let stamp = Date(timeIntervalSince1970: Double(event[0]))
            guard calendar.isDate(stamp, inSameDayAs: date) else { continue }
            let clock = calendar.dateComponents([.hour, .minute, .second], from: stamp)
            if let hour = clock.hour, let minute = clock.minute, let second = clock.second {
                labels[event[1]].append(hour * 3600 + minute * 60 + second)
            }
        }
        return labels
    }
}
