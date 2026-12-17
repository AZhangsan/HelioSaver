import ScreenSaver
import SwiftUI

/// Entry.m registers a distinct subclass for each wallpaper in the host process.
@MainActor
class SaverView: ScreenSaverView {
    // Swift can report the shared base type for subclasses registered at runtime.
    // Resolve the bundle through the instance selector supplied by Entry.m.
    @objc(saverBundle) dynamic var saver: Bundle { Bundle(for: type(of: self)) }
    private lazy var count = saver.infoDictionary?["HSScenes"] as? Int ?? 1
    private lazy var preferences = SaverPreferences(saver: saver, count: count)
    private lazy var local = LocalDaylight(saver: saver, count: count)
    @objc private(set) lazy var sun = Daylight(bundle: saver, liveEngine: true)
    @objc private(set) var picture: NSImage?
    @objc private(set) var scene = -1
    private var lastRefresh: Date?
    private var panel: NSPanel?

    override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        guard [1, 3, 5].contains(count) else { return nil }
        animationTimeInterval = count == 1 ? 30 : 1
        autoresizingMask = [.width, .height]
        if count > 1 {
            NotificationCenter.default.addObserver(self, selector: #selector(optionsChanged),
                                                   name: preferences.notification, object: nil)
        }
    }

    required init?(coder: NSCoder) { nil }

    override func startAnimation() {
        if count > 1 {
            preferences.synchronize()
            refreshLocation(starting: true)
        }
        selectScene(scene(at: Date()))
        super.startAnimation()
        needsDisplay = true
    }

    override func stopAnimation() {
        super.stopAnimation()
        picture = nil
        scene = -1
    }

    override func animateOneFrame() {
        guard count > 1 else { return }
        refreshLocation(starting: false)
        selectScene(scene(at: Date()))
    }

    private func refreshLocation(starting: Bool) {
        guard preferences.mode == SaverPreferences.local else { return }
        if starting || abs(lastRefresh?.timeIntervalSinceNow ?? .infinity) >= 1800 {
            lastRefresh = Date()
            let host = ProcessInfo.processInfo.processName.hasPrefix("legacyScreenSaver")
            if (window != nil || host) && (starting || (!isPreview && window?.isVisible == true)) {
                local.refresh(interactive: false)
            } else {
                local.read(force: true)
            }
        } else {
            local.read()
        }
    }

    @objc(sceneAtMinute:mode:schedule:)
    static func scene(atMinute minute: Int, mode: Int, schedule: [Int]) -> Int {
        if mode > 0 && mode <= schedule.count { return mode - 1 }
        return schedule.lastIndex { $0 <= minute } ?? schedule.count - 1
    }

    @objc(sceneAtDate:)
    func scene(at date: Date) -> Int {
        guard count > 1 else { return 0 }
        let mode = preferences.mode
        if mode == SaverPreferences.local, let current = local.scene(at: date) { return current }
        if mode == SaverPreferences.local || mode == SaverPreferences.hangzhou {
            let current = sun.scene(at: date)
            if current >= 0 { return current }
        }
        let clock = Calendar.autoupdatingCurrent.dateComponents([.hour, .minute], from: date)
        let minute = (clock.hour ?? 0) * 60 + (clock.minute ?? 0)
        return Self.scene(atMinute: minute, mode: mode, schedule: preferences.minutes)
    }

    @objc func selectScene(_ index: Int) {
        guard scene != index || picture == nil,
              let image = SaverImage.load(saver: saver, index: index, limit: isPreview ? 1024 : nil) else { return }
        picture = image
        scene = index
        needsDisplay = true
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        needsDisplay = true
    }

    @objc(cropForImage:viewport:centered:)
    static func crop(image: NSSize, viewport: NSSize, centered: Bool) -> NSRect {
        guard image.width > 0, image.height > 0, viewport.width > 0, viewport.height > 0 else { return .zero }
        let scale = max(viewport.width / image.width, viewport.height / image.height)
        let width = min(image.width, viewport.width / scale)
        let height = min(image.height, viewport.height / scale)
        return NSRect(x: (image.width - width) * (centered ? 0.5 : 0.27), y: (image.height - height) / 2,
                      width: width, height: height)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard !bounds.isEmpty else { return }
        if picture == nil { selectScene(scene(at: Date())) }
        guard let picture else { super.draw(dirtyRect); return }
        let source = Self.crop(image: picture.size, viewport: bounds.size, centered: count == 1 || preferences.centered)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current?.imageInterpolation = .high
        picture.draw(in: bounds, from: source, operation: .copy, fraction: 1, respectFlipped: true, hints: nil)
        NSGraphicsContext.restoreGraphicsState()
    }

    @objc private func optionsChanged() {
        if isAnimating || window != nil {
            animateOneFrame()
            needsDisplay = true
        }
    }

    override var hasConfigureSheet: Bool { count > 1 }

    override var configureSheet: NSWindow? {
        guard hasConfigureSheet else { return nil }
        if let panel, panel.isVisible { return panel }
        preferences.synchronize()
        local.read(force: true)
        let window = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 604, height: 336),
                             styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.title = saver.infoDictionary?["CFBundleDisplayName"] as? String ?? saver.bundleURL.lastPathComponent
        let options = OptionsView(saver: saver, title: window.title, preferences: preferences,
                                  local: local, sun: sun) { [weak window, weak self] result in
            guard let window else { return }
            if let parent = window.sheetParent { parent.endSheet(window, returnCode: result) }
            else if NSApp.modalWindow == window { NSApp.stopModal(withCode: result) }
            window.orderOut(nil)
            self?.panel = nil
        }
        window.contentView = NSHostingView(rootView: options)
        panel = window
        return window
    }
}
