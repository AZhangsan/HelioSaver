#import <ScreenSaver/ScreenSaver.h>
#import "HSDaylight.h"


#define CHECK(test) do { if (!(test)) { fprintf(stderr, "Check failed on line %d  %s\n", __LINE__, #test); exit(1); } } while (0)

@protocol HSMovingChecks
- (instancetype)initWithURL:(NSURL *)url latitude:(double)latitude longitude:(double)longitude;
- (NSArray *)eventsAroundDate:(NSDate *)date;
- (NSInteger)sceneAtDate:(NSDate *)date;
@end

@protocol HSRenderChecks
+ (NSRect)cropForImage:(NSSize)source viewport:(NSSize)target centered:(BOOL)centered;
+ (NSInteger)sceneAtMinute:(NSInteger)minute mode:(NSInteger)mode schedule:(NSArray *)times;
- (void)selectScene:(NSInteger)index;
- (NSInteger)sceneAtDate:(NSDate *)date;
@property(readonly) HSDaylight *sun;
@property(readonly) NSArray<NSTextField *> *sunLabels;
@property(readonly) NSImage *picture;
@property(readonly) NSInteger scene;
@property(readonly) NSArray<NSDatePicker *> *times;
@end

typedef ScreenSaverView<HSRenderChecks> HSView;

static void WritePNG(NSBitmapImageRep *rep, NSString *path) {
    NSData *file = [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    CHECK(file.length > 0 && [file writeToFile:path atomically:YES]);
}

static void Render(HSView *view, int w, int h, NSString *name) {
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
    if (name) WritePNG(bmp,name);
    printf("Frame %ld · %d × %d · opaque\n",(long)view.scene,w,h);
}

static void CheckSolar(NSBundle *bundle, HSView *view) {
    Class<HSRenderChecks> cls = bundle.principalClass;
    NSMutableArray *minutes = [NSMutableArray array];
    for (NSInteger i = 0; i < SCENES; i++) [minutes addObject:@(60 * (i + 1))];
    for (NSInteger i = 0; i < SCENES; i++) {
        NSInteger start = [minutes[i] integerValue];
        CHECK([cls sceneAtMinute:start mode:6 schedule:minutes] == i);
        CHECK([cls sceneAtMinute:start-1 mode:6 schedule:minutes] == (i+SCENES-1)%SCENES);
        CHECK([cls sceneAtMinute:0 mode:i+1 schedule:minutes] == i);
    }
    HSDaylight *live = view.sun;
    HSDaylight *cache = [[[live class] alloc] initWithSystemEngine:NO];
    NSDate *day = [live.calendar startOfDayForDate:NSDate.date];
    CHECK([cache sceneAtDate:day] >= 0 && cache.source == HSDaylightCalendar);
    CHECK([live sceneAtDate:day] >= 0 && live.source == HSDaylightSystem);
    for (int t = 0; t < 86400; t += 60) @autoreleasepool {
        NSDate *date = [day dateByAddingTimeInterval:t];
        NSInteger index = [live systemSceneAtDate:date];
        CHECK([live sceneAtDate:date] == index && [cache sceneAtDate:date] == index);
    }
    // Fixed test points exercise local schedules without requesting location access.
    const double points[][2] = {{51.51,-0.12}, {-33.86,151.21}};
    NSURL *url = [bundle URLForResource:@"Wallpaper" withExtension:@"heic"];
    Class engine = NSClassFromString(HELIO_ENGINE_CLASS);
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
    CHECK(argc == 3);
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
    NSBundle *bundle = [NSBundle bundleWithPath:@(argv[1])];
    CHECK(bundle && [bundle loadAndReturnError:NULL]);
    Class klass = bundle.principalClass;
    CHECK([klass isSubclassOfClass:ScreenSaverView.class]);
    HSView *outer = [[klass alloc] initWithFrame:NSMakeRect(0,0,1920,1080) isPreview:NO];
    HSView *inner = [[klass alloc] initWithFrame:NSMakeRect(0,0,1512,982) isPreview:NO];
    [outer startAnimation]; [inner startAnimation];
    CHECK([inner isAnimating]);
    if (SCENES > 1) {
        CHECK(inner.hasConfigureSheet && inner.configureSheet != nil);
        CHECK(inner.times.count == SCENES && inner.sunLabels.count == SCENES);
        CheckSolar(bundle,inner);
        puts("Hangzhou schedule matches macOS for all 1,440 minutes");
    }
    NSString *dir = @(argv[2]);
    [inner selectScene:SCENES == 1 ? 0 : 1];
    Render(inner,90,58,[dir stringByAppendingPathComponent:@"Thumbnail.png"]);
    Render(inner,180,116,[dir stringByAppendingPathComponent:@"Thumbnail@2x.png"]);
    [outer animateOneFrame]; [inner animateOneFrame];
    CHECK(outer.picture && inner.picture && outer.scene == inner.scene);
    Render(outer,3840,2160,nil); Render(inner,3024,1964,nil);
    [outer stopAnimation]; outer = nil;
    puts("Single display");
    for(int i=0;i<SCENES;i++) @autoreleasepool {
      [inner selectScene:i]; CHECK(inner.scene==i);
      Render(inner,3024,1964,nil); Render(inner,3840,2160,nil);
    }
    Render(inner,3024,1900,nil);
    [inner stopAnimation]; [inner startAnimation]; [inner animateOneFrame]; Render(inner,3024,1964,nil);
    puts("Reconnect second display");
    outer = [[klass alloc] initWithFrame:NSMakeRect(0,0,1920,1080) isPreview:NO];
    [outer startAnimation]; [inner animateOneFrame]; CHECK(outer.scene==inner.scene);
    Render(outer,3840,2160,nil); Render(inner,3024,1964,nil);
    [outer stopAnimation]; [inner stopAnimation]; puts("Rendering checks passed");
 }
}
