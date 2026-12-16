#import <Foundation/Foundation.h>

static inline NSURL *HSLocationURL(NSURL *saver) {
    // 屏保与内置定位程序共用用户资源库里的时间表，屏保本身只读。
    NSURL *savers = saver.URLByDeletingLastPathComponent;
    NSURL *library = savers.URLByDeletingLastPathComponent;
    if (![savers.lastPathComponent isEqual:@"Screen Savers"] ||
        ![library.lastPathComponent isEqual:@"Library"] ||
        [library.path isEqual:@"/Library"]) {
        library = [NSFileManager.defaultManager URLsForDirectory:NSLibraryDirectory
                                                     inDomains:NSUserDomainMask].firstObject;
    }
    NSURL *support = [library URLByAppendingPathComponent:@"Application Support" isDirectory:YES];
    NSString *domain = [NSBundle bundleWithURL:saver].bundleIdentifier;
    if (!domain.length) return nil;
    NSURL *directory = [support URLByAppendingPathComponent:domain isDirectory:YES];
    return [directory URLByAppendingPathComponent:@"Sunlight.plist"];
}
