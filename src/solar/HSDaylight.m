#import "HSDaylight.h"
#import <dlfcn.h>

@protocol HSSolarQueries
- (instancetype)initWithURL:(NSURL *)url;
- (NSArray *)transitionsFromMidnight:(NSDate *)date;
- (NSInteger)sceneAtDate:(NSDate *)date;
@end

static BOOL HSCheckTransitions(NSArray *values) {
    if (![values isKindOfClass:NSArray.class] || values.count == 0) return NO;
    NSInteger previous = -1;
    for (NSArray *pair in values) {
        if (![pair isKindOfClass:NSArray.class] || pair.count != 2 ||
            ![pair[0] isKindOfClass:NSNumber.class] || ![pair[1] isKindOfClass:NSNumber.class]) return NO;
        NSInteger seconds = [pair[0] integerValue], index = [pair[1] integerValue];
        if (seconds <= previous || seconds >= 86400 || index < 0 || index >= SCENES) return NO;
        previous = seconds;
    }
    return [values[0][0] integerValue] == 0;
}

@implementation HSDaylight {
    NSBundle *_saver;
    id<HSSolarQueries> _system;
    NSDate *_midnight;
    NSArray *_events;
    NSDictionary<NSString *, NSArray *> *_days;
}

- (instancetype)initWithBundle:(NSBundle *)bundle systemEngine:(BOOL)enabled {
    if ((self = [super init])) {
        _saver = bundle;
        _calendar = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
        _calendar.timeZone = [NSTimeZone timeZoneWithName:@"Asia/Shanghai"];
        if (enabled) {
            // 将非公开的系统接口隔离到可选模块。系统不支持时主屏保仍可独立运行。
            static Class engineClass;
            static dispatch_once_t once;
            dispatch_once(&once, ^{
                NSURL *lib = [bundle.privateFrameworksURL URLByAppendingPathComponent:@"libHelioSolar.dylib"];
                engineClass = NSClassFromString(HELIO_ENGINE_CLASS);
                if (!engineClass && lib && dlopen(lib.fileSystemRepresentation, RTLD_NOW | RTLD_LOCAL)) {
                    engineClass = NSClassFromString(HELIO_ENGINE_CLASS);
                }
            });
            NSURL *url = [bundle URLForResource:@"Wallpaper" withExtension:@"heic"];
            if (url && [engineClass instancesRespondToSelector:@selector(transitionsFromMidnight:)])
                _system = [(id<HSSolarQueries>)[engineClass alloc] initWithURL:url];
        }
    }
    return self;
}

// 每天只计算一次。每次启动和跨过午夜时均按日期取表，兼容休眠和时间跳转。
- (NSInteger)sceneAtDate:(NSDate *)date {
    NSTimeInterval seconds = _midnight ? [date timeIntervalSinceDate:_midnight] : -1;
    if (seconds < 0 || seconds >= 86400) {
        _midnight = [_calendar startOfDayForDate:date];
        seconds = [date timeIntervalSinceDate:_midnight];
        _events = [_system transitionsFromMidnight:_midnight];
        _source = HSDaylightSystem;
        if (!HSCheckTransitions(_events)) {
            if (!_days) {
                NSURL *file = [_saver
                               URLForResource:@"Hangzhou" withExtension:@"plist"];
                if (file) _days = [NSDictionary dictionaryWithContentsOfURL:file];
            }
            _events = _days[@((long long)_midnight.timeIntervalSince1970).stringValue];
            _source = HSDaylightCalendar;
            if (!HSCheckTransitions(_events)) {
                _events = nil;
                _source = HSDaylightUnavailable;
            }
        }
        NSMutableArray *labels = [NSMutableArray array];
        for (int i=0; i<SCENES; ++i) [labels addObject:[NSMutableArray array]];
        for (NSArray *pair in _events) {
            if ([pair[0] integerValue] > 0) [labels[[pair[1] integerValue]] addObject:pair[0]];
        }
        _transitions = _events ? labels : nil;
    }
    for (NSArray *pair in _events.reverseObjectEnumerator)
        if ([pair[0] integerValue] <= seconds) return [pair[1] integerValue];
    return -1;
}

- (NSInteger)systemSceneAtDate:(NSDate *)date {
    return _system ? [_system sceneAtDate:date] : -1;
}
@end
