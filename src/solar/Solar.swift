import Foundation
import DynamicDesktop
import ImageIO

// 杭州坐标仅用于定位不可用时的备用日照表。
private struct SolarQuery: QueryContext {
    let date: Date
    let location: (latitude: Double, longitude: Double)
    var appearance: Appearance { .light }
}

final class SolarEngine: NSObject {
    let count: Int
    private let picture: DesktopPicture
    private let options = QueryOptions(rawValue: 0)
    private let position: (latitude: Double, longitude: Double)

    @objc(initWithURL:)
    convenience init?(url: URL) {
        self.init(url: url, latitude: 30 + 17.0/60, longitude: 120.15)
    }

    @objc(initWithURL:latitude:longitude:)
    init?(url: URL, latitude: Double, longitude: Double) {
        guard (-90.0...90.0).contains(latitude), (-180.0...180.0).contains(longitude) else { return nil }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        count = CGImageSourceGetCount(source)
        guard count == 3 || count == 5 else { return nil }
        position = (latitude, longitude)
        guard let desktop = factory(url: url), desktop.usesLocationServices else { return nil }
        picture = desktop
        super.init()
    }

    private func lookup(_ date: Date) -> (UInt32, Date) {
        picture.indexAndExpiration(options: options, context: SolarQuery(date: date, location: position))
    }

    @objc(sceneAtDate:)
    func scene(at date: Date) -> Int { Int(lookup(date).0) }

    // 以绝对时间记录每次画面变化。换时区、跨夏令时和高纬度地区均可跳过某些画面。
    @objc(eventsAroundDate:)
    func events(around now: Date) -> [[NSNumber]]? {
        let start = floor(now.timeIntervalSince1970) - 36*3600
        let end = start + 84*3600
        var t = start
        var result = [[NSNumber]]()
        var previous: UInt32?
        for _ in 0..<512 {
            let (index, next) = lookup(Date(timeIntervalSince1970: t))
            guard index < UInt32(count) else { return nil }
            if previous != index {
                var lo = result.last?.first?.doubleValue ?? t
                var hi = t
                if previous != nil {
                    lo = max(lo, t - 10)
                    while lo < hi {
                        let mid = floor((lo + hi)/2)
                        if scene(at: Date(timeIntervalSince1970: mid)) == Int(index) {
                            hi = mid
                        } else { lo = mid + 1 }
                    }
                }
                result.append([NSNumber(value: Int64(hi)), NSNumber(value: index)])
                previous = index
            }
            if t >= end { return result }
            let update = next.timeIntervalSince1970
            let proposed = update.isFinite && update > t ? floor(update) + 1 : t + 60
            t = min(proposed, t + 3600, end)
        }
        return nil
    }

    // 记录当地零点的状态和每次实际换图。同一幅画面可以在一天内多次出现。
    @objc(transitionsFromMidnight:)
    func transitions(from midnight: Date) -> [[NSNumber]]? {
        var t = midnight.timeIntervalSince1970
        let start = t, end = t + 86400
        var result = [[NSNumber]]()
        var previous: UInt32?
        for _ in 0..<512 {
            let (index, next) = lookup(Date(timeIntervalSince1970: t))
            guard index < UInt32(count) else { return nil }
            if index != previous {
                var edge = t
                while edge > start && edge > t - 10 &&
                    scene(at: Date(timeIntervalSince1970: edge-1)) == Int(index) { edge -= 1 }
                result.append([NSNumber(value:Int(edge-start)), NSNumber(value:index)])
                previous = index
            }
            if t >= end - 1 { return result }
            let nextTime = next.timeIntervalSince1970
            let check = nextTime.isFinite && nextTime > t ? floor(nextTime)+1 : t+60
            t = min(check, t+3600, end-1)
        }
        return nil
    }
}
