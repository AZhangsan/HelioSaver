#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, HSDaylightSource) {
    HSDaylightUnavailable,
    HSDaylightLive,
    HSDaylightCalendar
};

// 日照模式的时间全部以杭州当日零点为起点，单位为秒。
@interface HSDaylight : NSObject
@property(nonatomic, readonly) HSDaylightSource source;
@property(nonatomic, readonly) NSArray<NSArray<NSNumber *> *> *transitions;
@property(nonatomic, readonly) NSCalendar *calendar;
- (instancetype)initWithBundle:(NSBundle *)bundle liveEngine:(BOOL)enabled;
- (NSInteger)sceneAtDate:(NSDate *)date;
- (NSInteger)liveSceneAtDate:(NSDate *)date;
@end
