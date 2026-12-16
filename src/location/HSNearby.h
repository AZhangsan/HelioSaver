#import <AppKit/AppKit.h>

@interface HSNearby : NSObject
@property(nonatomic, readonly) NSString *state;
@property(nonatomic, readonly) NSDate *updated;
@property(nonatomic, readonly) NSArray *events;
@property(nonatomic, readonly) NSURL *file;
- (instancetype)initWithBundle:(NSBundle *)saver;
- (void)readIfNeeded:(BOOL)force;
- (void)refreshInteractive:(BOOL)interactive;
- (NSInteger)sceneAtDate:(NSDate *)date;
- (NSArray<NSArray<NSNumber *> *> *)transitionsAtDate:(NSDate *)date;
@end
