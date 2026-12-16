#import "HSNearby.h"
#import "HSLocationFile.h"
#import <os/log.h>

@implementation HSNearby {
    NSDate *_lastRead;
    NSDate *_checked;
    NSURL *_saver;
}
// Share location refreshes across displays of the same wallpaper.
static NSMutableDictionary<NSURL *, NSDate *> *launchTimes;

- (instancetype)initWithBundle:(NSBundle *)saver {
    if ((self = [super init])) {
        _saver = saver.bundleURL;
        _file = HSLocationURL(_saver);
        if (!launchTimes) launchTimes = [NSMutableDictionary dictionary];
        [self readIfNeeded:YES];
    }
    return self;
}

- (void)readIfNeeded:(BOOL)force {
    NSDate *lastLaunch = launchTimes[_saver];
    BOOL recent = lastLaunch && fabs(lastLaunch.timeIntervalSinceNow) < 125;
    if (!force && _lastRead && fabs(_lastRead.timeIntervalSinceNow) < (recent ? 0.8 : 15)) return;
    _lastRead = NSDate.date;
    NSDictionary *info = _file ? [NSDictionary dictionaryWithContentsOfURL:_file] : nil;
    _state = [info[@"state"] isKindOfClass:NSString.class] ? info[@"state"] : @"pending";
    _checked = [info[@"checked"] isKindOfClass:NSDate.class] ? info[@"checked"] : nil;
    _updated = nil;
    _events = nil;
    if (![@[@"ready", @"cached", @"unavailable"] containsObject:_state]) return;
    NSArray *entries = info[@"events"];
    NSDate *updated = info[@"updated"];
    if (![updated isKindOfClass:NSDate.class] || ![entries isKindOfClass:NSArray.class] ||
        !entries.count || entries.count>512) return;
    NSTimeInterval last = -DBL_MAX;
    for (NSArray *pair in entries) {
        if (![pair isKindOfClass:NSArray.class] || pair.count!=2 ||
            ![pair[0] isKindOfClass:NSNumber.class] || ![pair[1] isKindOfClass:NSNumber.class]) return;
        NSTimeInterval time = [pair[0] doubleValue];
        NSInteger index = [pair[1] integerValue];
        if (!isfinite(time) || time <= last || index < 0 || index >= SCENES) return;
        last = time;
    }
    _updated = updated;
    _events = entries;
}

- (void)refreshInteractive:(BOOL)interactive {
    [self readIfNeeded:YES];
    if (!interactive) {
        NSDate *lastLaunch = launchTimes[_saver];
        // 两个屏幕共用一次定位。未经用户请求，不从锁定屏幕发起首次授权。
        NSTimeInterval interval = [_state isEqual:@"ready"] ? 120 : 30;
        if ([_state isEqual:@"pending"] || (lastLaunch && fabs(lastLaunch.timeIntervalSinceNow) < 60) ||
            (_checked && fabs(_checked.timeIntervalSinceNow) < interval)) return;
    }
    NSURL *app = [_saver
                  URLByAppendingPathComponent:@"Contents/Helpers/HelioLocation.app"];
    NSWorkspaceOpenConfiguration *config = NSWorkspaceOpenConfiguration.configuration;
    config.activates = interactive;
    config.addsToRecentItems = NO;
    config.promptsUserIfNeeded = interactive;

    launchTimes[_saver] = NSDate.date;
    [NSWorkspace.sharedWorkspace openApplicationAtURL:app configuration:config
        completionHandler:^(NSRunningApplication *instance, NSError *error) {
            if (error) os_log_error(OS_LOG_DEFAULT,"HelioSaver helper launch error: %{public}ld",(long)error.code);
            else os_log(OS_LOG_DEFAULT,"HelioSaver location helper launched");
        }];
}

- (NSInteger)sceneAtDate:(NSDate *)date {
    if (!_updated || [date timeIntervalSinceDate:_updated] > 86400 ||
        [date timeIntervalSinceDate:_updated] < -120) return -1;
    for (NSArray *pair in _events.reverseObjectEnumerator) {
        if ([pair[0] doubleValue] <= date.timeIntervalSince1970) return [pair[1] integerValue];
    }
    return -1;
}

- (NSArray<NSArray<NSNumber *> *> *)transitionsAtDate:(NSDate *)date {
    NSCalendar *calendar = NSCalendar.autoupdatingCurrentCalendar;
    NSMutableArray *labels = [NSMutableArray array];
    for (int i=0; i<SCENES; ++i) [labels addObject:[NSMutableArray array]];
    // 第一条是时间范围起点的状态，并非一次切换。
    for (NSUInteger i=1; i<_events.count; ++i) {
        NSArray *pair = _events[i];
        NSDate *stamp = [NSDate dateWithTimeIntervalSince1970:[pair[0] doubleValue]];
        if (![calendar isDate:stamp inSameDayAsDate:date]) continue;
        NSDateComponents *clock = [calendar components:(NSCalendarUnitHour | NSCalendarUnitMinute | NSCalendarUnitSecond)
                                               fromDate:stamp];
        [labels[[pair[1] integerValue]] addObject:@(clock.hour * 3600 + clock.minute * 60 + clock.second)];
    }
    return labels;
}
@end
