import XCTest

final class HelioSaverTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_797_350_400)

    func testExistingLocationCache() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let legacy: [String: Any] = [
            "state": "cached", "checked": now, "updated": now,
            "events": [[1_797_350_400, 4], [1_797_373_038, 0]]
        ]
        try PropertyListSerialization.data(fromPropertyList: legacy, format: .xml, options: 0).write(to: file)
        let cache = try XCTUnwrap(LocationSchedule.read(file))
        XCTAssertEqual(cache.validEvents(count: 5)?.count, 2)
        XCTAssertNil(cache.validEvents(count: 3))
        XCTAssertTrue(cache.isCurrent(at: now.addingTimeInterval(86_400)))
        XCTAssertFalse(cache.isCurrent(at: now.addingTimeInterval(86_401)))
        try cache.write(to: file)
        XCTAssertEqual(LocationSchedule.read(file)?.events, cache.events)
        let permissions = try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int
        XCTAssertEqual(permissions, 0o600)
    }

    func testScheduleRejectsInvalidRows() {
        for rows in [[], [[0]], [[0, 1], [0, 2]], [[0, -1]], [[1, 1], [0, 0]]] {
            let cache = LocationSchedule(state: .ready, checked: now, updated: now, events: rows)
            XCTAssertNil(cache.validEvents(count: 3))
        }
        let denied = LocationSchedule(state: .denied, checked: now, updated: now, events: [[0, 0]])
        XCTAssertNil(denied.validEvents(count: 3))
    }

    func testManualTimes() {
        let settings = SaverPreferences(saver: Bundle(for: Self.self), count: 3)
        XCTAssertEqual(settings.defaultMinutes, [360, 900, 1080])
        XCTAssertTrue(settings.valid([0, 600, 1439]))
        XCTAssertFalse(settings.valid([360, 360, 1080]))
        XCTAssertFalse(settings.valid([360, 900, 1440]))
        XCTAssertFalse(settings.valid([360, 900]))
    }

    func testSolarChangesWithSeason() throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Sydney-Opera-House", withExtension: "heic"))
        let engine = try XCTUnwrap(SolarEngine(url: url))
        let winter = try XCTUnwrap(engine.transitions(from: now))
        let summer = try XCTUnwrap(engine.transitions(from: now.addingTimeInterval(182 * 86_400)))
        XCTAssertEqual(winter.map { $0[1].intValue }, [4, 0, 1, 2, 3, 4])
        XCTAssertEqual(summer.map { $0[1].intValue }, [4, 0, 1, 2, 3, 4])
        XCTAssertLessThan(summer[1][0].intValue, winter[1][0].intValue)
        XCTAssertGreaterThan(summer[5][0].intValue, winter[5][0].intValue)
    }
}
