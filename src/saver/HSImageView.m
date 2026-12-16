#import "HSImageView.h"
#import <ImageIO/ImageIO.h>

@implementation HSImageView
+ (NSBundle *)saverBundle { return [NSBundle bundleForClass:self]; }
- (instancetype)initWithFrame:(NSRect)frame isPreview:(BOOL)preview {
    if ((self = [super initWithFrame:frame isPreview:preview])) {
        _scene = -1;
        self.animationTimeInterval = 30;
        self.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    }
    return self;
}
- (void)startAnimation { [self selectScene:self.currentScene]; [super startAnimation]; }
- (void)stopAnimation { [super stopAnimation]; self.picture = nil; self.scene = -1; }
- (void)animateOneFrame {}
- (NSInteger)currentScene { return 0; }
- (BOOL)centered { return YES; }

// 只解码当前画面。两个屏幕共用同一张原图，设置面板使用较小的预览图。
+ (NSImage *)imageAtIndex:(NSInteger)index maxPixelSize:(NSInteger)limit {
    static __weak NSImage *shared;
    static Class sharedOwner;
    static NSInteger sharedIndex = -1;
    NSImage *existing = shared;
    if (!limit && sharedOwner == self && sharedIndex == index && existing) return existing;
    NSURL *url = [[self saverBundle]
                  URLForResource:@"Wallpaper" withExtension:@"heic"];
    if (!url) return nil;
    CGImageSourceRef source = CGImageSourceCreateWithURL((__bridge CFURLRef)url, NULL);
    if (!source) return nil;
    CGImageRef image = NULL;
    if (index >= 0 && (size_t)index < CGImageSourceGetCount(source)) {
        NSDictionary *meta = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(source,index,NULL));
        NSInteger side = MAX([meta[@"PixelWidth"] integerValue], [meta[@"PixelHeight"] integerValue]);
        if (limit > 0 || [meta[@"Orientation"] integerValue] > 1) {
            NSDictionary *opts = @{(__bridge NSString *)kCGImageSourceCreateThumbnailFromImageAlways:@YES,
                                   (__bridge NSString *)kCGImageSourceCreateThumbnailWithTransform:@YES,
                                   (__bridge NSString *)kCGImageSourceThumbnailMaxPixelSize:@(limit > 0 ? MIN(limit,side) : side)};
            image = CGImageSourceCreateThumbnailAtIndex(source, index, (__bridge CFDictionaryRef)opts);
        }
        if (!image) image = CGImageSourceCreateImageAtIndex(source, index, NULL);
    }
    CFRelease(source);
    if (!image) return nil;
    NSImage *picture = [[NSImage alloc] initWithCGImage:image
        size:NSMakeSize(CGImageGetWidth(image), CGImageGetHeight(image))];
    CGImageRelease(image);
    picture.cacheMode = NSImageCacheNever;
    if (!limit) { sharedOwner = self; sharedIndex = index; shared = picture; }
    return picture;
}

- (void)selectScene:(NSInteger)index {
    if (self.scene == index && self.picture) return;
    NSImage *picture = [self.class imageAtIndex:index maxPixelSize:self.isPreview ? 1024 : 0];
    if (picture) {
        self.picture = picture;
        self.scene = index;
        self.needsDisplay = YES;
    }
}

- (void)setFrameSize:(NSSize)newSize {
    [super setFrameSize:newSize];
    self.needsDisplay = YES;
}

// 用当前视图的宽高比计算可见区域。屏幕较窄时裁左右，较宽时裁上下。
+ (NSRect)cropForImage:(NSSize)size viewport:(NSSize)viewport centered:(BOOL)centered {
    if (size.width <= 0 || size.height <= 0 || viewport.width <= 0 || viewport.height <= 0)
        return NSZeroRect;
    CGFloat scale = MAX(viewport.width / size.width, viewport.height / size.height);
    CGFloat w = MIN(size.width, viewport.width / scale);
    CGFloat h = MIN(size.height, viewport.height / scale);
    // 默认居中。选择偏左时，保留左侧更多画面。
    CGFloat x = (size.width - w) * (centered ? 0.5 : 0.27);
    return NSMakeRect(x, (size.height - h) / 2, w, h);
}

- (void)drawRect:(NSRect)dirtyRect {
    if (NSIsEmptyRect(self.bounds)) return;
    if (!self.picture) [self selectScene:self.currentScene];
    if (!self.picture) { [super drawRect:dirtyRect]; return; }
    NSRect crop = [HSImageView cropForImage:self.picture.size viewport:self.bounds.size
                                           centered:self.centered];
    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext.currentContext.imageInterpolation = NSImageInterpolationHigh;
    [self.picture drawInRect:self.bounds fromRect:crop operation:NSCompositingOperationCopy
                    fraction:1.0 respectFlipped:YES hints:nil];
    [NSGraphicsContext restoreGraphicsState];
}

@end
