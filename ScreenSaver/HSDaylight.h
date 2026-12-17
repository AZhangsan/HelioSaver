#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, HSDaylightSource) {
    HSDaylightUnavailable,
    HSDaylightLive,
    HSDaylightCalendar
};

// 日照模式的时间全部以杭州当日零点为起点，单位为秒。
NS_SWIFT_NAME(Daylight)
@interface HSDaylight : NSObject
@property(nonatomic, readonly) HSDaylightSource source;
@property(nonatomic, readonly, nullable) NSArray<NSArray<NSNumber *> *> *transitions;
@property(nonatomic, readonly) NSCalendar *calendar;
- (instancetype)initWithBundle:(NSBundle *)bundle liveEngine:(BOOL)enabled NS_SWIFT_NAME(init(bundle:liveEngine:));
- (NSInteger)sceneAtDate:(NSDate *)date NS_SWIFT_NAME(scene(at:));
- (NSInteger)liveSceneAtDate:(NSDate *)date;
@end

NS_ASSUME_NONNULL_END
