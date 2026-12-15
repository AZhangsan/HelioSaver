import Foundation

// 只生成编译器所需的模块与链接声明。屏保在运行时使用 macOS 自带的实现。
public enum Appearance { case light, dark }
public struct QueryOptions {
    public init(rawValue: UInt64) { fatalError() }
}
public protocol QueryContext {
    var date: Date { get }
    var location: (latitude: Double, longitude: Double) { get }
    var appearance: Appearance { get }
}
public protocol DesktopPicture {
    var usesLocationServices: Bool { get }
    func indexAndExpiration(options: QueryOptions, context: QueryContext) -> (UInt32, Date)
}
public func factory(url: URL) -> DesktopPicture? { fatalError() }
