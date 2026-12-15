#import <AppKit/AppKit.h>
#import <CoreLocation/CoreLocation.h>
#import <dlfcn.h>
#import <os/log.h>
#import "HSLocationFile.h"

@protocol HSLocationSun
- (instancetype)initWithURL:(NSURL *)url latitude:(double)latitude longitude:(double)longitude;
- (NSArray *)eventsAroundDate:(NSDate *)date;
@end

@interface HSLocationApp : NSObject <NSApplicationDelegate, CLLocationManagerDelegate>
@property(nonatomic,strong) CLLocationManager *manager;
@property(nonatomic,strong) NSURL *saver;
@property(nonatomic,strong) NSURL *file;
@property(nonatomic,strong) CLLocation *latest;
@property(nonatomic,strong) NSDate *fixDate;
@property(nonatomic) BOOL silent, requesting, updating, done;
@end

@implementation HSLocationApp
- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    self.silent = [NSProcessInfo.processInfo.arguments containsObject:@"--refresh"];
    self.saver = NSBundle.mainBundle.bundleURL.URLByDeletingLastPathComponent
                 .URLByDeletingLastPathComponent.URLByDeletingLastPathComponent;
    self.file = HSLocationURL(self.saver);
    // 屏保宿主在沙盒中，启动参数有时会被系统忽略。自动更新曾授权的时间表时保持静默。
    NSDictionary *last = [NSDictionary dictionaryWithContentsOfURL:self.file];
    self.silent = self.silent || (last && ![last[@"state"] isEqual:@"pending"] &&
        ![NSProcessInfo.processInfo.arguments containsObject:@"--authorize"]);
    self.manager = [[CLLocationManager alloc] init];
    self.manager.desiredAccuracy = kCLLocationAccuracyHundredMeters;
    self.manager.delegate = self;
    [self performSelector:@selector(timedOut) withObject:nil afterDelay:120];
    // 等待 Core Location 的首次回调，避免把正在读取的授权状态当成未授权。
}

- (void)updatePermission {
    if (self.done) return;
    CLAuthorizationStatus status = self.manager.authorizationStatus;
    if (status == kCLAuthorizationStatusDenied || status == kCLAuthorizationStatusRestricted) {
        [self finish:@"denied" events:nil];
    } else if (status == kCLAuthorizationStatusNotDetermined) {
        if (self.silent) { [self finish:@"pending" events:nil]; return; }
        if (!self.requesting) {
            self.requesting = YES;
            [NSApp activateIgnoringOtherApps:YES];
            [self.manager requestWhenInUseAuthorization];
        }
    } else if (status == kCLAuthorizationStatusAuthorized && !self.done) {
        if (!self.updating) {
            self.updating = YES;
            [NSObject cancelPreviousPerformRequestsWithTarget:self];
            [self performSelector:@selector(timedOut) withObject:nil afterDelay:40];
            [self rememberFix:self.manager.location];
            [self.manager requestLocation];
            [self performSelector:@selector(retry) withObject:nil afterDelay:15];
        }
    }
}
- (void)retry {
    if (self.done || self.manager.authorizationStatus != kCLAuthorizationStatusAuthorized) return;
    [self.manager stopUpdatingLocation];
    self.manager.desiredAccuracy = kCLLocationAccuracyBest;
    [self.manager startUpdatingLocation];
}

- (void)locationManagerDidChangeAuthorization:(CLLocationManager *)manager { [self updatePermission]; }
- (void)locationManager:(CLLocationManager *)manager didUpdateLocations:(NSArray<CLLocation *> *)locations {
    if (self.done || manager.authorizationStatus != kCLAuthorizationStatusAuthorized) return;
    for (CLLocation *location in locations) [self rememberFix:location];
    if (self.latest && fabs(self.latest.timestamp.timeIntervalSinceNow)<=180)
        [self calculate:self.latest];
}

- (void)rememberFix:(CLLocation *)location {
    if (!location || !CLLocationCoordinate2DIsValid(location.coordinate) ||
        location.horizontalAccuracy < 0 || location.horizontalAccuracy > 50000 ||
        location.timestamp.timeIntervalSinceNow > 30 || location.timestamp.timeIntervalSinceNow < -86400) return;
    if (!self.latest || [location.timestamp compare:self.latest.timestamp]==NSOrderedDescending)
        self.latest = location;
}

- (void)calculate:(CLLocation *)location {
    if (self.done || self.manager.authorizationStatus != kCLAuthorizationStatusAuthorized) return;
    if (!location) return;
    self.fixDate = location.timestamp;
    [self.manager stopUpdatingLocation];
    NSURL *lib = [self.saver URLByAppendingPathComponent:@"Contents/Frameworks/libHelioSolar.dylib"];
    NSURL *image = [self.saver URLByAppendingPathComponent:@"Contents/Resources/Wallpaper.heic"];
    if (!dlopen(lib.fileSystemRepresentation, RTLD_NOW | RTLD_LOCAL)) {
        [self finish:@"unavailable" events:nil]; return;
    }
    Class cls = NSClassFromString(HELIO_ENGINE_CLASS);
    id<HSLocationSun> engine = [(id<HSLocationSun>)[cls alloc] initWithURL:image
                            latitude:location.coordinate.latitude longitude:location.coordinate.longitude];
    NSArray *events = [engine eventsAroundDate:NSDate.date];
    BOOL fresh = fabs(self.fixDate.timeIntervalSinceNow)<=180;
    [self finish:events.count ? (fresh ? @"ready" : @"cached") : @"unavailable" events:events];
}
- (void)locationManager:(CLLocationManager *)manager didFailWithError:(NSError *)error {
    if ([error.domain isEqual:kCLErrorDomain] && error.code == kCLErrorLocationUnknown) return;
    [self finish:[error.domain isEqual:kCLErrorDomain] && error.code == kCLErrorDenied ?
        @"denied" : @"unavailable" events:nil];
}
- (void)timedOut {
    [self rememberFix:self.manager.location];
    [self calculate:self.latest];
    [self finish:self.manager.authorizationStatus == kCLAuthorizationStatusNotDetermined ?
        @"pending" : @"unavailable" events:nil];
}
- (void)finish:(NSString *)state events:(NSArray *)events {
    if (self.done) return;
    self.done = YES;
    os_log(OS_LOG_DEFAULT,"HelioLocation result=%{public}s",state.UTF8String);
    self.manager.delegate = nil;
    [self.manager stopUpdatingLocation];
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
    NSDate *now = NSDate.date;
    NSMutableDictionary *result = [@{@"state":state, @"checked":now} mutableCopy];
    if (events.count) {
        result[@"events"] = events;
        result[@"updated"] = self.fixDate;
    } else if ([state isEqual:@"unavailable"]) {
        NSDictionary *last = [NSDictionary dictionaryWithContentsOfURL:self.file];
        NSDate *date = last[@"updated"];
        if ([date isKindOfClass:NSDate.class] && fabs(date.timeIntervalSinceNow) < 86400 &&
            [last[@"events"] isKindOfClass:NSArray.class]) {
            result[@"updated"] = date;
            result[@"events"] = last[@"events"];
        }
    }
    NSFileManager *files = NSFileManager.defaultManager;
    NSError *error = nil;
    BOOL saved = [files createDirectoryAtURL:self.file.URLByDeletingLastPathComponent
                withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:&error]
              && [result writeToURL:self.file error:&error];
    if (saved) [files setAttributes:@{NSFilePosixPermissions:@0600} ofItemAtPath:self.file.path error:NULL];
    if (!self.silent && !saved) {
        NSAlert *alert = [NSAlert new];
        alert.messageText = NSLocalizedString(@"schedule.error", nil);
        alert.informativeText = NSLocalizedString(@"schedule.help", nil);
        [alert addButtonWithTitle:NSLocalizedString(@"ok", nil)];
        [alert runModal];
    }
    [NSApp terminate:nil];
}
@end

int main(void) {
    @autoreleasepool {
        NSApplication *app = NSApplication.sharedApplication;
        __attribute__((objc_precise_lifetime)) HSLocationApp *delegate = [HSLocationApp new];
        app.delegate = delegate;
        [app run];
        (void)delegate;
    }
    return 0;
}
