#import "HSDaylight.h"
#import <dlfcn.h>

@protocol HSSolarQueries
- (instancetype)initWithURL:(NSURL *)url;
- (NSArray *)transitionsFromMidnight:(NSDate *)date;
- (NSInteger)sceneAtDate:(NSDate *)date;
@end

static BOOL HSCheckTransitions(NSArray *values, NSInteger count) {
    if (![values isKindOfClass:NSArray.class] || values.count == 0) return NO;
    NSInteger previous = -1;
    for (NSArray *pair in values) {
        if (![pair isKindOfClass:NSArray.class] || pair.count != 2 ||
            ![pair[0] isKindOfClass:NSNumber.class] || ![pair[1] isKindOfClass:NSNumber.class]) return NO;
        NSInteger seconds = [pair[0] integerValue], index = [pair[1] integerValue];
        if (seconds <= previous || seconds >= 86400 || index < 0 || index >= count) return NO;
        previous = seconds;
    }
    return [values[0][0] integerValue] == 0;
}

@implementation HSDaylight {
    NSBundle *_saver;
    NSInteger _count;
    id<HSSolarQueries> _live;
    NSDate *_midnight;
    NSArray *_events;
    NSDictionary<NSString *, NSArray *> *_days;
}

- (instancetype)initWithBundle:(NSBundle *)bundle liveEngine:(BOOL)enabled {
    if ((self = [super init])) {
        _saver = bundle;
        _count = [bundle.infoDictionary[@"HSScenes"] integerValue];
        _calendar = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
        _calendar.timeZone = [NSTimeZone timeZoneWithName:@"Asia/Shanghai"];
        if (enabled) {
            // 日照模块不可用时，屏保仍能读取随包提供的日历。
            static Class engineClass;
            static dispatch_once_t once;
            dispatch_once(&once, ^{
                NSURL *lib = [bundle.privateFrameworksURL URLByAppendingPathComponent:@"libHelioSolar.dylib"];
                engineClass = NSClassFromString(bundle.infoDictionary[@"HSSolarClass"]);
                if (!engineClass && lib && dlopen(lib.fileSystemRepresentation, RTLD_NOW | RTLD_LOCAL)) {
                    engineClass = NSClassFromString(bundle.infoDictionary[@"HSSolarClass"]);
                }
            });
            NSURL *url = [bundle URLForResource:@"Wallpaper" withExtension:@"heic"];
            if (url && [engineClass instancesRespondToSelector:@selector(transitionsFromMidnight:)])
                _live = [(id<HSSolarQueries>)[engineClass alloc] initWithURL:url];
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
        _events = [_live transitionsFromMidnight:_midnight];
        _source = HSDaylightLive;
        if (!HSCheckTransitions(_events, _count)) {
            if (!_days) {
                NSURL *file = [_saver
                               URLForResource:@"Hangzhou" withExtension:@"plist"];
                if (file) _days = [NSDictionary dictionaryWithContentsOfURL:file];
            }
            _events = _days[@((long long)_midnight.timeIntervalSince1970).stringValue];
            _source = HSDaylightCalendar;
            if (!HSCheckTransitions(_events, _count)) {
                _events = nil;
                _source = HSDaylightUnavailable;
            }
        }
        NSMutableArray *labels = [NSMutableArray array];
        for (int i=0; i<_count; ++i) [labels addObject:[NSMutableArray array]];
        for (NSArray *pair in _events) {
            if ([pair[0] integerValue] > 0) [labels[[pair[1] integerValue]] addObject:pair[0]];
        }
        _transitions = _events ? labels : nil;
    }
    for (NSArray *pair in _events.reverseObjectEnumerator)
        if ([pair[0] integerValue] <= seconds) return [pair[1] integerValue];
    return -1;
}

- (NSInteger)liveSceneAtDate:(NSDate *)date {
    return _live ? [_live sceneAtDate:date] : -1;
}
@end
