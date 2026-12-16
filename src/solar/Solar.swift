import Foundation
import ImageIO

// The same engine runs during export and inside the location helper.
private struct SolarMetadata: Decodable {
    struct Sample: Decodable {
        let i: Double
        let a: Double
        let z: Double
    }
    let si: [Sample]

    static func load(_ url: URL) -> [Sample]? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let count = CGImageSourceGetCount(source)
        guard count == 3 || count == 5,
              let metadata = CGImageSourceCopyMetadataAtIndex(source, 0, nil),
              let encoded = CGImageMetadataCopyStringValueWithPath(
                metadata, nil, "apple_desktop:solar" as CFString) as String?,
              encoded.utf8.count <= 1_048_576,
              let data = Data(base64Encoded: encoded.components(separatedBy: .whitespacesAndNewlines).joined()),
              let rows = try? PropertyListDecoder().decode(Self.self, from: data).si,
              rows.allSatisfy({ row in
                  row.i >= 0 && row.i < Double(count) && row.i.rounded() == row.i &&
                  (-90...90).contains(row.a) && (0...360).contains(row.z)
              }), Set(rows.map { Int($0.i) }).count >= 2 else { return nil }
        return rows
    }
}

// A HEIC may reuse a frame on both sides of noon. Build two independent
// sequences of altitude boundaries so the azimuth wrap at north is harmless.
private struct SolarTrack {
    private struct Boundary {
        let altitude: Double
        let frame: Int
    }
    private let changes: [Boundary]
    private let lowest: Int

    init(_ samples: [SolarMetadata.Sample], rising: Bool) {
        let side = samples.filter {
            $0.z == 0 || $0.z == 360 || (rising ? $0.z <= 180 : $0.z >= 180)
        }
        let ordered = (side.isEmpty ? samples : side).sorted { $0.a < $1.a }
        lowest = Int(ordered[0].i)
        var edges = [Boundary]()
        for (lower, upper) in zip(ordered, ordered.dropFirst()) where lower.i != upper.i {
            let middle = (lower.a + upper.a) / 2
            // Empirical shifts in degrees, measured against the Hangzhou
            // schedules on macOS 15.7.7. These affect frame choice only.
            let twilight = rising ? -1.0 : -0.5
            let daylight = rising ? -0.28 : 0.18
            let phase = min(1, max(0, middle / 10))
            let edge = middle + twilight + phase * (daylight - twilight)
            edges.append(Boundary(altitude: edge, frame: Int(upper.i)))
        }
        changes = edges
    }

    func frame(at altitude: Double) -> Int {
        var low = 0, high = changes.count
        while low < high {
            let mid = (low + high) / 2
            if altitude < changes[mid].altitude { high = mid } else { low = mid + 1 }
        }
        return low == 0 ? lowest : changes[low - 1].frame
    }
}

final class SolarEngine: NSObject {
    private let morning: SolarTrack
    private let afternoon: SolarTrack
    private let latitudeSin: Double
    private let latitudeCos: Double
    private let longitude: Double
    private static let radians = Double.pi / 180

    @objc(initWithURL:)
    convenience init?(url: URL) {
        self.init(url: url, latitude: 30 + 17.0/60, longitude: 120.15)
    }

    @objc(initWithURL:latitude:longitude:)
    init?(url: URL, latitude: Double, longitude: Double) {
        guard (-90.0...90.0).contains(latitude), (-180.0...180.0).contains(longitude),
              let samples = SolarMetadata.load(url) else { return nil }
        morning = SolarTrack(samples, rising: true)
        afternoon = SolarTrack(samples, rising: false)
        latitudeSin = sin(latitude * Self.radians)
        latitudeCos = cos(latitude * Self.radians)
        self.longitude = longitude
        super.init()
    }

    // US Naval Observatory solar coordinates, sidereal time and horizon coordinates.
    // https://aa.usno.navy.mil/faq/sun_approx
    // https://aa.usno.navy.mil/faq/GAST
    // https://aa.usno.navy.mil/faq/alt_az
    private func frame(at seconds: Double) -> Int {
        let rad = Self.radians
        let days = (seconds - 946_728_000) / 86_400  // J2000.0
        let anomaly = rad * (357.529 + 0.98560028 * days)
        let mean = 280.459 + 0.98564736 * days
        let ecliptic = rad * (mean + 1.915 * sin(anomaly) + 0.020 * sin(2 * anomaly))
        let tilt = rad * (23.439 - 0.00000036 * days)
        let ascension = atan2(cos(tilt) * sin(ecliptic), cos(ecliptic))
        let sinDeclination = sin(tilt) * sin(ecliptic)
        let cosDeclination = sqrt(1 - sinDeclination * sinDeclination)
        let hour = rad * (280.460625 + 360.985647364185 * days + longitude) - ascension
        let height = latitudeSin * sinDeclination + latitudeCos * cosDeclination * cos(hour)
        let altitude = asin(max(-1, min(1, height))) / rad
        let track = sin(hour) < 0 ? morning : afternoon
        return track.frame(at: altitude)
    }

    @objc(sceneAtDate:)
    func scene(at date: Date) -> Int { frame(at: date.timeIntervalSince1970) }

    // Scan at minute intervals and refine each detected change to a whole second.
    // The first entry is the active frame at the start of the window.
    private func events(start: Double, duration: Int, absolute: Bool) -> [[NSNumber]]? {
        let origin = absolute ? Int64(start) : 0
        var previous = frame(at: start)
        var result = [[NSNumber(value: origin), NSNumber(value: previous)]]
        var elapsed = 0
        while elapsed < duration - 1 {
            let next = min(elapsed + 60, duration - 1)
            let current = frame(at: start + Double(next))
            if current != previous {
                var low = elapsed + 1, high = next
                while low < high {
                    let mid = (low + high) / 2
                    if frame(at: start + Double(mid)) == previous { low = mid + 1 }
                    else { high = mid }
                }
                previous = frame(at: start + Double(low))
                guard result.count < 512 else { return nil }
                result.append([NSNumber(value: origin + Int64(low)), NSNumber(value: previous)])
                elapsed = low
            } else {
                elapsed = next
            }
        }
        return result
    }

    @objc(eventsAroundDate:)
    func events(around now: Date) -> [[NSNumber]]? {
        events(start: floor(now.timeIntervalSince1970) - 36 * 3600, duration: 84 * 3600, absolute: true)
    }

    @objc(transitionsFromMidnight:)
    func transitions(from midnight: Date) -> [[NSNumber]]? {
        events(start: midnight.timeIntervalSince1970, duration: 86400, absolute: false)
    }
}
