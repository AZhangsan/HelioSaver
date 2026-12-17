import AppKit
import CoreLocation
import os

@main
@MainActor
final class LocationHelper: NSObject, NSApplicationDelegate, @preconcurrency CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var latest: CLLocation?
    private var silent = false
    private var requesting = false
    private var updating = false
    private var done = false
    private let saverURL = Bundle.main.bundleURL.deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    private lazy var file = Bundle(url: saverURL).flatMap(LocationSchedule.file)

    static func main() {
        let app = NSApplication.shared
        let delegate = LocationHelper()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = ProcessInfo.processInfo.arguments
        let previous = LocationSchedule.read(file)
        // A sandboxed host may omit launch arguments on automatic refresh.
        silent = args.contains("--refresh") ||
            (previous != nil && previous?.state != .pending && !args.contains("--authorize"))
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        perform(#selector(timedOut), with: nil, afterDelay: 120)
        manager.delegate = self
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard !done else { return }
        switch manager.authorizationStatus {
        case .denied, .restricted:
            finish(.denied)
        case .notDetermined:
            if silent { finish(.pending); return }
            guard !requesting else { return }
            requesting = true
            NSApp.activate()
            manager.requestWhenInUseAuthorization()
        case .authorizedAlways:
            guard !updating else { return }
            updating = true
            NSObject.cancelPreviousPerformRequests(withTarget: self)
            perform(#selector(timedOut), with: nil, afterDelay: 40)
            remember(manager.location)
            manager.requestLocation()
            perform(#selector(retry), with: nil, afterDelay: 15)
        @unknown default:
            finish(.unavailable)
        }
    }

    @objc private func retry() {
        guard !done, manager.authorizationStatus == .authorizedAlways else { return }
        manager.stopUpdatingLocation()
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.startUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard !done, manager.authorizationStatus == .authorizedAlways else { return }
        for location in locations { remember(location) }
        if let latest, abs(latest.timestamp.timeIntervalSinceNow) <= 180 { calculate(latest) }
    }

    private func remember(_ location: CLLocation?) {
        guard let location, CLLocationCoordinate2DIsValid(location.coordinate),
              (0...50_000).contains(location.horizontalAccuracy),
              (-86_400...30).contains(location.timestamp.timeIntervalSinceNow),
              location.timestamp > (latest?.timestamp ?? .distantPast) else { return }
        latest = location
    }

    private func calculate(_ location: CLLocation) {
        let image = saverURL.appendingPathComponent("Contents/Resources/Wallpaper.heic")
        let point = location.coordinate
        guard let engine = SolarEngine(url: image, latitude: point.latitude, longitude: point.longitude),
              let events = engine.events(around: Date()), !events.isEmpty else {
            finish(.unavailable)
            return
        }
        let fresh = abs(location.timestamp.timeIntervalSinceNow) <= 180
        finish(fresh ? .ready : .cached, updated: location.timestamp,
               events: events.map { $0.map(\.intValue) })
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let code = (error as? CLError)?.code
        if code == .locationUnknown { return }
        finish(code == .denied ? .denied : .unavailable)
    }

    @objc private func timedOut() {
        remember(manager.location)
        if manager.authorizationStatus == .authorizedAlways, let latest { calculate(latest) }
        else { finish(manager.authorizationStatus == .notDetermined ? .pending : .unavailable) }
    }

    private func finish(_ state: LocationSchedule.State, updated: Date? = nil, events: [[Int]]? = nil) {
        guard !done else { return }
        done = true
        manager.delegate = nil
        manager.stopUpdatingLocation()
        NSObject.cancelPreviousPerformRequests(withTarget: self)
        var result = LocationSchedule(state: state, checked: Date(), updated: updated, events: events)
        if state == .unavailable, let last = LocationSchedule.read(file), last.isCurrent(at: result.checked),
           last.state != .denied, last.state != .pending {
            result.updated = last.updated
            result.events = last.events
        }
        Logger().info("HelioLocation result \(state.rawValue, privacy: .public)")
        do {
            guard let file else { throw CocoaError(.fileNoSuchFile) }
            try result.write(to: file)
        } catch {
            if !silent {
                let alert = NSAlert()
                alert.messageText = NSLocalizedString("schedule.error", comment: "")
                alert.informativeText = NSLocalizedString("schedule.help", comment: "")
                alert.addButton(withTitle: NSLocalizedString("ok", comment: ""))
                alert.runModal()
            }
        }
        NSApp.terminate(nil)
    }
}
