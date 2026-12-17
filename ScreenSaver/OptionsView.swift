import SwiftUI

/// The system owns the sheet. Keep edits local until the user confirms.
@MainActor
struct OptionsView: View {
    private let title: String
    private let strings: Bundle
    private let preferences: SaverPreferences
    private let local: LocalDaylight
    private let sun: Daylight
    private let images: [NSImage?]
    private let close: (NSApplication.ModalResponse) -> Void

    @State private var mode: Int
    @State private var centered: Bool
    @State private var minutes: [Int]
    @State private var now = Date()
    @State private var invalid = false
    @State private var locating = false

    init(saver: Bundle, title: String, preferences: SaverPreferences, local: LocalDaylight,
         sun: Daylight, close: @escaping (NSApplication.ModalResponse) -> Void) {
        self.title = title
        self.preferences = preferences
        self.local = local
        self.sun = sun
        self.close = close
        let language = Bundle.preferredLocalizations(from: saver.localizations,
                                                      forPreferences: Locale.preferredLanguages).first
        strings = language.flatMap { saver.url(forResource: $0, withExtension: "lproj") }
            .flatMap(Bundle.init(url:)) ?? saver
        images = (0..<preferences.count).map { SaverImage.load(saver: saver, index: $0, limit: 300) }
        _mode = State(initialValue: preferences.mode)
        _centered = State(initialValue: preferences.centered)
        _minutes = State(initialValue: preferences.minutes)
    }

    private func text(_ key: String) -> String {
        strings.localizedString(forKey: key, value: nil, table: nil)
    }

    private var names: [String] {
        if images.count == 3 { return [text("scene.first"), text("scene.second"), text("scene.third")] }
        return [text("scene.dawn"), text("scene.day"), text("scene.afternoon"), text("scene.dusk"), text("scene.night")]
    }

    private var refreshTitle: String {
        switch local.state {
        case .pending: text("allow")
        case .denied: text("settings")
        default: text("refresh")
        }
    }

    private var display: (message: String, transitions: [[Int]]?) {
        if mode == SaverPreferences.manual {
            return (invalid ? text("order") : text("manual.help"), nil)
        }
        let here = mode == SaverPreferences.local
        guard here || mode == SaverPreferences.hangzhou else { return (text("single.help"), nil) }
        if here, local.scene(at: now) != nil, let updated = local.updated {
            let formatter = DateFormatter()
            formatter.dateFormat = text("date")
            let status = local.state == .ready ? text("current") : text("last")
            return (String(format: text("updated"), status, formatter.string(from: updated)), local.transitions(on: now))
        }
        _ = sun.scene(at: now)
        guard let events = sun.transitions else {
            return (text("fallback"), preferences.minutes.map { [$0 * 60] })
        }
        let message: String
        if here {
            switch local.state {
            case .pending: message = text("pending")
            case .denied: message = text("denied")
            default: message = text("unavailable")
            }
        } else {
            let day = sun.calendar.dateComponents([.month, .day], from: now)
            let source = sun.source == .live ? text("live") : text("cache")
            message = String(format: text("hangzhou"), day.month ?? 0, day.day ?? 0, source)
        }
        return (message, events.map { $0.map(\.intValue) })
    }

    private func time(_ index: Int) -> Binding<Date> {
        Binding {
            Date(timeIntervalSinceReferenceDate: Double(minutes[index] * 60))
        } set: { newValue in
            let seconds = Int(newValue.timeIntervalSinceReferenceDate.rounded())
            minutes[index] = ((seconds % 86400 + 86400) % 86400) / 60
            invalid = false
        }
    }

    var body: some View {
        let info = display
        VStack(spacing: 0) {
            HStack {
                Text(title).font(.system(size: 19, weight: .semibold)).lineLimit(1).truncationMode(.tail)
                Spacer()
                Picker("", selection: $mode) {
                    Text(text("mode.local")).tag(SaverPreferences.local)
                    Text(text("mode.fixed")).tag(SaverPreferences.hangzhou)
                    Text(text("mode.manual")).tag(SaverPreferences.manual)
                    Divider()
                    ForEach(names.indices, id: \.self) { index in
                        Text(text("mode.single") + names[index]).tag(index + 1)
                    }
                }
                .labelsHidden().frame(width: 216)
            }.padding(.top, 20)
            Spacer()
            HStack(spacing: 9) {
                ForEach(images.indices, id: \.self) { index in
                    VStack(spacing: 7) {
                        if let image = images[index] {
                            Image(nsImage: image).resizable().scaledToFit()
                                .frame(width: 104, height: 59).clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                        Text(names[index])
                        Group {
                            if mode == SaverPreferences.manual {
                                DatePicker("", selection: time(index), displayedComponents: .hourAndMinute)
                                    .labelsHidden().environment(\.locale, Locale(identifier: "en_GB"))
                                    .environment(\.timeZone, TimeZone(secondsFromGMT: 0)!)
                            } else if let events = info.transitions {
                                let values = events[index].map { seconds in
                                    let minute = ((seconds + 30) / 60) % 1440
                                    return String(format: "%02d:%02d", minute / 60, minute % 60)
                                }
                                let label = values.isEmpty ? "—" : values.joined(separator: " · ")
                                Text(label).monospacedDigit().font(.system(size: values.count > 1 ? 12 : 17))
                                    .lineLimit(1).minimumScaleFactor(0.75).help(label)
                            } else { Color.clear }
                        }.frame(width: 104, height: 27)
                    }.frame(width: 104)
                }
            }
            Spacer()
            Text(locating && mode == SaverPreferences.local ? text("locating") : info.message)
                .foregroundStyle(invalid && mode == SaverPreferences.manual ? Color.red : Color.secondary)
                .frame(maxWidth: .infinity, alignment: .leading).lineLimit(2)
            HStack {
                Toggle(text("center"), isOn: $centered).toggleStyle(.checkbox)
                Spacer()
                if mode == SaverPreferences.local {
                    Button(refreshTitle) { refresh() }
                }
            }.frame(height: 44)
            Divider()
            HStack {
                Button(text("reset")) {
                    mode = SaverPreferences.local
                    minutes = preferences.defaultMinutes
                    invalid = false
                    centered = true
                }
                Spacer()
                Button(text("cancel")) { close(.cancel) }.keyboardShortcut(.cancelAction)
                Button(text("save")) { save() }.keyboardShortcut(.defaultAction)
            }.frame(height: 56)
        }
        .padding(.horizontal, 24)
        .frame(width: 604, height: 336)
        .background(Color(nsColor: .windowBackgroundColor))
        .task(id: mode) {
            invalid = false
            guard mode == SaverPreferences.local || mode == SaverPreferences.hangzhou else { return }
            while !Task.isCancelled {
                if mode == SaverPreferences.local { local.read(force: true) }
                now = Date()
                do { try await Task.sleep(for: .seconds(mode == SaverPreferences.local ? 1 : 30)) } catch { return }
                locating = false
            }
        }
    }

    private func refresh() {
        if local.state == .denied,
           let settings = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices") {
            NSWorkspace.shared.open(settings)
        }
        local.refresh(interactive: true)
        locating = true
    }

    private func save() {
        NSApp.keyWindow?.makeFirstResponder(nil)
        if mode == SaverPreferences.manual && !preferences.valid(minutes) {
            invalid = true
            return
        }
        preferences.save(mode: mode, minutes: minutes, centered: centered)
        close(.OK)
    }
}
