#import <ScreenSaver/ScreenSaver.h>

@interface HSImageView : ScreenSaverView
@property(nonatomic, strong) NSImage *picture;
@property(nonatomic) NSInteger scene;
+ (NSBundle *)saverBundle;
- (NSInteger)currentScene;
- (void)selectScene:(NSInteger)index;
- (BOOL)centered;
+ (NSImage *)imageAtIndex:(NSInteger)index maxPixelSize:(NSInteger)limit;
+ (NSRect)cropForImage:(NSSize)size viewport:(NSSize)viewport centered:(BOOL)centered;
@end
