#import <ScreenSaver/ScreenSaver.h>
#import "HSDaylight.h"


#define CHECK(test) do { if (!(test)) { fprintf(stderr, "Check failed on line %d  %s\n", __LINE__, #test); exit(1); } } while (0)

@protocol HSMovingChecks
- (instancetype)initWithURL:(NSURL *)url latitude:(double)latitude longitude:(double)longitude;
- (NSArray *)eventsAroundDate:(NSDate *)date;
- (NSInteger)sceneAtDate:(NSDate *)date;
@end

@protocol HSRenderChecks
+ (NSBundle *)saverBundle;
- (NSBundle *)saverBundle;
+ (NSRect)cropForImage:(NSSize)source viewport:(NSSize)target centered:(BOOL)centered;
+ (NSInteger)sceneAtMinute:(NSInteger)minute mode:(NSInteger)mode schedule:(NSArray *)times;
- (void)selectScene:(NSInteger)index;
- (NSInteger)sceneAtDate:(NSDate *)date;
@property(readonly) HSDaylight *sun;
@property(readonly) NSImage *picture;
@property(readonly) NSInteger scene;
@end

typedef ScreenSaverView<HSRenderChecks> HSView;

static void Render(HSView *view, int w, int h) {
    view.frame = NSMakeRect(0, 0, w, h);
    NSBitmapImageRep *bmp = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
        pixelsWide:w pixelsHigh:h bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO
        colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:w*4 bitsPerPixel:32];
    CHECK(bmp != nil);
    memset(bmp.bitmapData, 0, w*h*4);
    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithBitmapImageRep:bmp];
    [view drawRect:view.bounds];
    [NSGraphicsContext restoreGraphicsState];
    CHECK(view.picture != nil);
    NSSize input = view.picture.size;
    NSRect crop = [(Class<HSRenderChecks>)view.class cropForImage:input
                        viewport:NSMakeSize(w, h) centered:YES];
    CHECK(fabs(crop.size.width / crop.size.height - (double)w / h) < 1e-6);
    CHECK(fabs(NSMidX(crop) - input.width/2) < 0.001);
    CHECK(fabs(NSMidY(crop) - input.height/2) < 0.001);
    CHECK(NSMinX(crop) >= 0 && NSMinY(crop) >= 0);
    CHECK(fabs(crop.size.width - input.width) < 0.001 || fabs(crop.size.height - input.height) < 0.001);
    const unsigned char *p = bmp.bitmapData;
    unsigned long long sums[4] = {0};
    for (int i = 0; i < w*h; i++) {
        CHECK(p[i*4+3] == 255);
        int c = p[i*4] + p[i*4 + 1] + p[i*4 + 2];
        if (i < w) sums[0] += c;
        if (i >= (h-1)*w) sums[1] += c;
        if (i%w == 0) sums[2] += c;
        if (i%w == w-1) sums[3] += c;
    }
    for (int i=0; i<4; i++) if (sums[i]==0) puts("The source has a black edge.");
    printf("Frame %ld · %d × %d · opaque\n",(long)view.scene,w,h);
}

static void CheckSolar(NSBundle *bundle, HSView *view, int count) {
    Class<HSRenderChecks> cls = bundle.principalClass;
    NSMutableArray *minutes = [NSMutableArray array];
    for (NSInteger i = 0; i < count; i++) [minutes addObject:@(60 * (i + 1))];
    for (NSInteger i = 0; i < count; i++) {
        NSInteger start = [minutes[i] integerValue];
        CHECK([cls sceneAtMinute:start mode:6 schedule:minutes] == i);
        CHECK([cls sceneAtMinute:start-1 mode:6 schedule:minutes] == (i+count-1)%count);
        CHECK([cls sceneAtMinute:0 mode:i+1 schedule:minutes] == i);
    }
    HSDaylight *live = view.sun;
    HSDaylight *cache = [[[live class] alloc] initWithBundle:bundle liveEngine:NO];
    NSDate *day = [live.calendar startOfDayForDate:NSDate.date];
    CHECK([cache sceneAtDate:day] >= 0 && cache.source == HSDaylightCalendar);
    CHECK([live sceneAtDate:day] >= 0 && live.source == HSDaylightLive);
    for (int t = 0; t < 86400; t += 60) @autoreleasepool {
        NSDate *date = [day dateByAddingTimeInterval:t];
        NSInteger index = [live liveSceneAtDate:date];
        CHECK([live sceneAtDate:date] == index && [cache sceneAtDate:date] == index);
    }
    // Fixed test points exercise local schedules without requesting location access.
    const double points[][2] = {{51.51,-0.12}, {-33.86,151.21}};
    NSURL *url = [bundle URLForResource:@"Wallpaper" withExtension:@"heic"];
    Class engine = NSClassFromString(bundle.infoDictionary[@"HSSolarClass"]);
    for (int i = 0; i < 2; i++) {
        id<HSMovingChecks> model = [(id<HSMovingChecks>)[engine alloc]
            initWithURL:url latitude:points[i][0] longitude:points[i][1]];
        NSArray *events = [model eventsAroundDate:day];
        CHECK(events.count > 0);
        for (int t = 0; t < 86400; t += 900) {
            NSDate *date = [day dateByAddingTimeInterval:t];
            NSInteger index = -1;
            for (NSArray *pair in events.reverseObjectEnumerator) {
                if ([pair[0] doubleValue] <= date.timeIntervalSince1970) {
                    index = [pair[1] integerValue];
                    break;
                }
            }
            CHECK(index == [model sceneAtDate:date]);
        }
    }
}

int main(int argc, const char *argv[]) {
 @autoreleasepool {
    CHECK(argc >= 2);
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
    NSBundle *bundle = [NSBundle bundleWithPath:@(argv[1])];
    CHECK(bundle && [bundle loadAndReturnError:NULL]);
    Class klass = bundle.principalClass;
    CHECK([klass isSubclassOfClass:ScreenSaverView.class]);
    int count = [bundle.infoDictionary[@"HSScenes"] intValue];
    CHECK(count == 1 || count == 3 || count == 5);
    CHECK([[(Class<HSRenderChecks>)klass saverBundle].bundleIdentifier isEqual:bundle.bundleIdentifier]);
    HSView *outer = [[klass alloc] initWithFrame:NSMakeRect(0,0,1920,1080) isPreview:NO];
    HSView *inner = [[klass alloc] initWithFrame:NSMakeRect(0,0,1512,982) isPreview:NO];
    CHECK([outer.saverBundle.bundleURL isEqual:bundle.bundleURL]);
    [outer startAnimation]; [inner startAnimation];
    CHECK([inner isAnimating]);
    if (count > 1) {
        CHECK(inner.hasConfigureSheet && inner.configureSheet != nil);
        NSWindow *sheet = inner.configureSheet;
        CHECK(sheet.contentView != nil);
        [sheet.contentView layoutSubtreeIfNeeded];
        CHECK(sheet.contentView.fittingSize.width >= 600);
        CHECK(sheet.contentView.fittingSize.height >= 330);
        CheckSolar(bundle,inner,count);
        CHECK(inner.sun.transitions.count == count);
        puts("Hangzhou schedule matches live solar calculation for all 1,440 minutes");
    }
    for (NSString *name in @[@"Thumbnail", @"Thumbnail@2x"]) {
        NSURL *url = [bundle URLForResource:name withExtension:@"png"];
        NSImageRep *bitmap = [NSBitmapImageRep imageRepWithContentsOfURL:url];
        int scale = [name hasSuffix:@"@2x"] ? 2 : 1;
        CHECK(bitmap && bitmap.pixelsWide == 90*scale && bitmap.pixelsHigh == 58*scale);
    }
    [inner selectScene:count == 1 ? 0 : 1];
    Render(inner,90,58);
    Render(inner,180,116);
    [outer animateOneFrame]; [inner animateOneFrame];
    CHECK(outer.picture && inner.picture && outer.scene == inner.scene);
    CHECK(outer.picture == inner.picture);
    Render(outer,3840,2160); Render(inner,3024,1964);
    [outer stopAnimation]; outer = nil;
    puts("Single display");
    for(int i=0;i<count;i++) @autoreleasepool {
      [inner selectScene:i]; CHECK(inner.scene==i);
      Render(inner,3024,1964); Render(inner,3840,2160);
    }
    Render(inner,3024,1900);
    [inner stopAnimation]; [inner startAnimation]; [inner animateOneFrame]; Render(inner,3024,1964);
    puts("Reconnect second display");
    outer = [[klass alloc] initWithFrame:NSMakeRect(0,0,1920,1080) isPreview:NO];
    [outer startAnimation]; [inner animateOneFrame]; CHECK(outer.scene==inner.scene);
    Render(outer,3840,2160); Render(inner,3024,1964);
    for (int i = 2; i < argc; ++i) {
        NSBundle *other = [NSBundle bundleWithPath:@(argv[i])];
        CHECK([other loadAndReturnError:NULL]);
        Class second = other.principalClass;
        CHECK(second && second != klass && [second superclass] == [klass superclass]);
        CHECK([[(Class<HSRenderChecks>)second saverBundle].bundleIdentifier isEqual:other.bundleIdentifier]);
        HSView *next = [[second alloc] initWithFrame:outer.frame isPreview:NO];
        CHECK([next.saverBundle.bundleURL isEqual:other.bundleURL]);
        [outer selectScene:0]; [next selectScene:0];
        CHECK(outer.picture && next.picture && outer.picture != next.picture);
        CHECK([outer.configureSheet.title isEqual:bundle.infoDictionary[@"CFBundleDisplayName"]]);
        CHECK([next.configureSheet.title isEqual:other.infoDictionary[@"CFBundleDisplayName"]]);
        CHECK([next.sun sceneAtDate:NSDate.date] >= 0);
        CHECK(next.sun.transitions.count == [other.infoDictionary[@"HSScenes"] integerValue]);
        CHECK(outer.sun.transitions.count == count);
        puts("Independent screen savers share one renderer");
    }
    [outer stopAnimation]; [inner stopAnimation]; puts("Rendering checks passed");
 }
}
