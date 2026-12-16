#import "HSImageView.h"
#import "HSDaylight.h"
#import "HSNearby.h"
#import <os/log.h>

// The fixed scene tags use 1 through SCENES. Manual and Hangzhou use stable tags.
enum { HSSun = 0, HSManual = 6, HSHangzhou = 7 };

static NSString *HSText(NSBundle *strings, NSString *key) {
    return [strings localizedStringForKey:key value:nil table:nil];
}

#if SCENES == 3
static NSArray *HSNames(NSBundle *strings) { return @[HSText(strings, @"scene.first"), HSText(strings, @"scene.second"), HSText(strings, @"scene.third")]; }
static NSArray *HSDefaultTimes(void) { return @[@360, @900, @1080]; }
#else
static NSArray *HSNames(NSBundle *strings) { return @[HSText(strings, @"scene.dawn"), HSText(strings, @"scene.day"), HSText(strings, @"scene.afternoon"), HSText(strings, @"scene.dusk"), HSText(strings, @"scene.night")]; }
static NSArray *HSDefaultTimes(void) { return @[@360, @480, @990, @1080, @1140]; }
#endif

static BOOL HSValidTimes(NSArray *times) {
    if (![times isKindOfClass:NSArray.class] || times.count != SCENES) return NO;
    NSInteger previous = -1;
    for (NSNumber *time in times) {
        if (![time isKindOfClass:NSNumber.class] || time.integerValue <= previous ||
            time.integerValue >= 1440) return NO;
        previous = time.integerValue;
    }
    return YES;
}

@interface HSPanelBackground : NSView
@end

@implementation HSPanelBackground
- (void)drawRect:(NSRect)rect {
    [NSColor.windowBackgroundColor setFill];
    NSRectFill(rect);
}
@end

@interface HSDynamicView : HSImageView
@property(nonatomic, strong) ScreenSaverDefaults *prefs;
@property(nonatomic, strong) NSBundle *strings;
@property(nonatomic, copy) NSString *optionsNotification;
@property(nonatomic, strong) NSPanel *optionsPanel;
@property(nonatomic, strong) NSPopUpButton *modePicker;
@property(nonatomic, strong) NSButton *framing;
@property(nonatomic, strong) NSArray<NSDatePicker *> *times;
@property(nonatomic, strong) NSTextField *message;
@property(nonatomic, strong) HSDaylight *daylight;
@property(nonatomic, strong) HSNearby *nearby;
@property(nonatomic, strong) NSDate *lastRefresh;
@property(nonatomic, strong) NSButton *locate;
@property(nonatomic, strong) NSTimer *panelClock;
@property(nonatomic) BOOL usedLocal;
@property(nonatomic, strong) NSArray<NSTextField *> *sunLabels;
@end

@implementation HSDynamicView
- (instancetype)initWithFrame:(NSRect)frame isPreview:(BOOL)preview {
    if ((self = [super initWithFrame:frame isPreview:preview])) {
        NSBundle *saver = [self.class saverBundle];
        NSArray *languages = [NSBundle preferredLocalizationsFromArray:saver.localizations
                                                        forPreferences:NSLocale.preferredLanguages];
        NSString *folder = [languages.firstObject stringByAppendingPathExtension:@"lproj"];
        if (folder) _strings = [NSBundle bundleWithURL:[saver.resourceURL URLByAppendingPathComponent:folder]];
        if (!_strings) _strings = saver;
        _nearby = [[HSNearby alloc] initWithBundle:saver];
        _prefs = [ScreenSaverDefaults defaultsForModuleWithName:saver.bundleIdentifier];
        _optionsNotification = [saver.bundleIdentifier stringByAppendingString:@".optionsChanged"];
        self.animationTimeInterval = 1;
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(optionsChanged:)
                                                   name:self.optionsNotification object:nil];
    }
    return self;
}

- (NSArray *)schedule {
    NSArray *times = [self.prefs arrayForKey:@"Minutes"];
    return HSValidTimes(times) ? times : HSDefaultTimes();
}

+ (NSInteger)sceneAtMinute:(NSInteger)minute mode:(NSInteger)mode schedule:(NSArray *)times {
    if (mode >= 1 && mode <= SCENES) return mode - 1;
    for (NSInteger i = SCENES - 1; i >= 0; i--) {
        if (minute >= [times[i] integerValue]) return i;
    }
    return SCENES - 1;
}

- (HSDaylight *)sun {
    if (!self.daylight) self.daylight = [[HSDaylight alloc] initWithBundle:[self.class saverBundle] systemEngine:YES];
    return self.daylight;
}

- (NSInteger)sceneAtDate:(NSDate *)date {
    NSInteger mode = [self.prefs integerForKey:@"Mode"];
    if (mode == HSSun) {
        NSInteger local = [self.nearby sceneAtDate:date];
        if ((local >= 0) != self.usedLocal) {
            self.usedLocal = local >= 0;
            os_log(OS_LOG_DEFAULT,"HelioSaver location schedule in use: %{public}d",self.usedLocal);
        }
        if (local >= 0) return local;
    }
    if (mode == HSSun || mode == HSHangzhou) {
        NSInteger selected = [self.sun sceneAtDate:date];
        if (selected >= 0) return selected;
    }
    NSDateComponents *now = [NSCalendar.autoupdatingCurrentCalendar
        components:(NSCalendarUnitHour | NSCalendarUnitMinute) fromDate:date];
    return [self.class sceneAtMinute:now.hour * 60 + now.minute mode:mode schedule:self.schedule];
}

- (NSInteger)currentScene { return [self sceneAtDate:NSDate.date]; }

- (void)refreshLocationIfNeeded:(BOOL)starting {
    if ([self.prefs integerForKey:@"Mode"] != HSSun) return;
    if (starting || !self.lastRefresh || fabs(self.lastRefresh.timeIntervalSinceNow) >= 1800) {
        self.lastRefresh = NSDate.date;
        [self.nearby readIfNeeded:YES];
        BOOL host = [NSProcessInfo.processInfo.processName hasPrefix:@"legacyScreenSaver"];
        if ((self.window || host) && (starting || (!self.isPreview && self.window.visible)))
            [self.nearby refreshInteractive:NO];
    } else [self.nearby readIfNeeded:NO];
}

- (void)startAnimation {
    [self.prefs synchronize];
    [self refreshLocationIfNeeded:YES];
    [super startAnimation];
    os_log(OS_LOG_DEFAULT,"HelioSaver mode=%{public}ld local=%{public}d scene=%{public}ld",
        (long)[self.prefs integerForKey:@"Mode"],self.usedLocal,(long)self.scene);
    self.needsDisplay = YES;
}

- (void)animateOneFrame {
    [self refreshLocationIfNeeded:NO];
    [self selectScene:self.currentScene];
}
- (void)optionsChanged:(NSNotification *)note {
    if (self.isAnimating || self.window) {
        [self animateOneFrame];
        self.needsDisplay = YES;
    }
}
- (BOOL)centered { return ![self.prefs boolForKey:@"LeftBias"]; }

- (BOOL)hasConfigureSheet { return YES; }

- (NSWindow *)configureSheet {
    if (!self.optionsPanel) [self buildPanel];
    [self.prefs synchronize];
    [self.nearby readIfNeeded:YES];
    [self loadMode:[self.prefs integerForKey:@"Mode"] times:self.schedule];
    [self.panelClock invalidate];
    __weak HSDynamicView *weakSelf = self;
    self.panelClock = [NSTimer scheduledTimerWithTimeInterval:1 repeats:YES block:^(NSTimer *timer) {
        HSDynamicView *view = weakSelf;
        if (!view || !view.optionsPanel.visible) { [timer invalidate]; return; }
        if (view.modePicker.selectedItem.tag == HSSun) {
            [view.nearby readIfNeeded:YES];
            [view modeChanged:nil];
        }
    }];
    self.framing.state = [self.prefs boolForKey:@"LeftBias"] ? NSControlStateValueOff : NSControlStateValueOn;
    return self.optionsPanel;
}

- (void)buildPanel {
    self.optionsPanel = [[NSPanel alloc] initWithContentRect:NSMakeRect(0, 0, 604, 336)
        styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
    self.optionsPanel.releasedWhenClosed = NO;
    self.optionsPanel.title = [self.class saverBundle].infoDictionary[@"CFBundleDisplayName"];
    NSView *content = [[HSPanelBackground alloc] initWithFrame:self.optionsPanel.contentView.bounds];
    self.optionsPanel.contentView = content;
    NSTextField *heading = [NSTextField labelWithString:[self.class saverBundle].infoDictionary[@"CFBundleDisplayName"]];
    heading.lineBreakMode = NSLineBreakByTruncatingTail;
    heading.font = [NSFont systemFontOfSize:19 weight:NSFontWeightSemibold];
    heading.frame = NSMakeRect(24, 288, 326, 28);
    [content addSubview:heading];
    self.modePicker = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(370, 287, 212, 29) pullsDown:NO];
    [self.modePicker addItemWithTitle:HSText(self.strings, @"mode.local")];
    [self.modePicker addItemWithTitle:HSText(self.strings, @"mode.fixed")];
    self.modePicker.lastItem.tag = HSHangzhou;
    [self.modePicker addItemWithTitle:HSText(self.strings, @"mode.manual")];
    self.modePicker.lastItem.tag = HSManual;
    [self.modePicker.menu addItem:NSMenuItem.separatorItem];
    self.modePicker.itemArray.firstObject.tag = HSSun;
    for (NSInteger i = 0; i < SCENES; ++i) {
        [self.modePicker addItemWithTitle:[HSText(self.strings, @"mode.single") stringByAppendingString:HSNames(self.strings)[i]]];
        self.modePicker.lastItem.tag = i+1;
    }
    self.modePicker.target = self;
    self.modePicker.action = @selector(modeChanged:);
    [content addSubview:self.modePicker];
    NSMutableArray *pickers = [NSMutableArray array];
    NSMutableArray *labels = [NSMutableArray array];
    for (NSInteger i = 0; i < SCENES; i++) {
        CGFloat x = 24 + (5-SCENES)*56.5 + 113*i;
        NSImageView *tile = [NSImageView imageViewWithImage:
            [self.class imageAtIndex:i maxPixelSize:300]];
        tile.frame = NSMakeRect(x, 200, 104, 59);
        tile.wantsLayer = YES;
        tile.layer.cornerRadius = 6;
        tile.layer.masksToBounds = YES;
        tile.imageScaling = NSImageScaleProportionallyUpOrDown;
        [content addSubview:tile];
        NSTextField *label = [NSTextField labelWithString:HSNames(self.strings)[i]];
        label.frame = NSMakeRect(x, 171, 104, 22);
        label.alignment = NSTextAlignmentCenter;
        [content addSubview:label];
        NSDatePicker *picker = [[NSDatePicker alloc] initWithFrame:NSMakeRect(x + 5, 136, 94, 27)];
        picker.locale = [NSLocale localeWithLocaleIdentifier:@"en_GB"];
        picker.timeZone = [NSTimeZone timeZoneForSecondsFromGMT:0];
        picker.datePickerStyle = NSDatePickerStyleTextFieldAndStepper;
        picker.datePickerElements = NSDatePickerElementFlagHourMinute;
        picker.bezeled = YES;
        picker.drawsBackground = YES;
        [content addSubview:picker];
        [pickers addObject:picker];
        NSTextField *time = [NSTextField labelWithString:@""];
        time.frame = NSMakeRect(x, 137, 104, 25);
        time.alignment = NSTextAlignmentCenter;
        time.lineBreakMode = NSLineBreakByTruncatingTail;
        [content addSubview:time];
        [labels addObject:time];
    }
    self.times = pickers;
    self.sunLabels = labels;
    self.message = [NSTextField labelWithString:@""];
    self.message.frame = NSMakeRect(24, 101, 556, 23);
    [content addSubview:self.message];
    self.framing = [NSButton checkboxWithTitle:HSText(self.strings, @"center") target:nil action:NULL];
    self.framing.frame = NSMakeRect(22, 72, 250, 23);
    [content addSubview:self.framing];
    self.locate = [NSButton buttonWithTitle:HSText(self.strings, @"refresh") target:self action:@selector(updateLocation:)];
    self.locate.frame = NSMakeRect(424, 66, 164, 32);
    [content addSubview:self.locate];
    NSBox *divider = [[NSBox alloc] initWithFrame:NSMakeRect(24, 59, 556, 1)];
    divider.boxType = NSBoxSeparator;
    [content addSubview:divider];
    NSButton *reset = [NSButton buttonWithTitle:HSText(self.strings, @"reset") target:self action:@selector(reset:)];
    reset.frame = NSMakeRect(16, 12, 100, 34);
    [content addSubview:reset];
    NSButton *cancel = [NSButton buttonWithTitle:HSText(self.strings, @"cancel") target:self action:@selector(cancel:)];
    cancel.frame = NSMakeRect(412, 12, 85, 34);
    cancel.keyEquivalent = @"\033";
    [content addSubview:cancel];
    NSButton *ok = [NSButton buttonWithTitle:HSText(self.strings, @"save") target:self action:@selector(save:)];
    ok.frame = NSMakeRect(498, 12, 88, 34);
    ok.keyEquivalent = @"\r";
    [content addSubview:ok];
}

- (void)loadMode:(NSInteger)mode times:(NSArray *)times {
    [self.modePicker selectItemWithTag:mode >= 0 && mode <= HSHangzhou ? mode : HSSun];
    for (NSInteger i = 0; i < SCENES; i++) {
        self.times[i].dateValue = [NSDate dateWithTimeIntervalSinceReferenceDate:[times[i] integerValue]*60];
    }
    [self modeChanged:nil];
}

- (void)updateLocation:(id)sender {
    if ([self.nearby.state isEqual:@"denied"]) {
        [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices"]];
        [self.nearby refreshInteractive:YES];
        return;
    }
    [self.nearby refreshInteractive:YES];
    self.message.stringValue = HSText(self.strings, @"locating");
}

// One picture may appear at both dawn and dusk. Keep every start time.
- (void)displayTransitions:(NSArray<NSArray<NSNumber *> *> *)transitions {
    for (NSInteger i = 0; i < SCENES; ++i) {
        NSMutableArray *starts = [NSMutableArray array];
        NSArray *seconds = transitions ? transitions[i] : @[@([self.schedule[i] integerValue] * 60)];
        for (NSNumber *value in seconds) {
            NSInteger minute = ((value.integerValue + 30) / 60) % 1440;
            [starts addObject:[NSString stringWithFormat:@"%02ld:%02ld",(long)minute/60,(long)minute%60]];
        }
        NSTextField *label = self.sunLabels[i];
        label.font = [NSFont monospacedDigitSystemFontOfSize:starts.count > 1 ? 12 : 17
                                                     weight:NSFontWeightMedium];
        label.stringValue = starts.count ? [starts componentsJoinedByString:@" · "] : @"—";
        label.toolTip = label.stringValue;
    }
}

- (void)modeChanged:(id)sender {
    NSInteger mode = self.modePicker.selectedItem.tag;
    BOOL solar = mode == HSSun || mode == HSHangzhou;
    self.locate.hidden = mode != HSSun;
    for (NSDatePicker *picker in self.times) {
        picker.enabled = mode == HSManual;
        picker.hidden = mode != HSManual;
    }
    for (NSTextField *label in self.sunLabels) label.hidden = !solar;
    self.message.textColor = NSColor.secondaryLabelColor;
    if (!solar) {
        self.message.stringValue = mode == HSManual ? HSText(self.strings, @"manual.help") :
            HSText(self.strings, @"single.help");
        return;
    }

    NSDate *today = NSDate.date;
    BOOL here = (mode == HSSun);
    BOOL current = here && [self.nearby sceneAtDate:today] >= 0;
    self.locate.title = [self.nearby.state isEqual:@"pending"] ? HSText(self.strings, @"allow") :
                        [self.nearby.state isEqual:@"denied"] ? HSText(self.strings, @"settings") : HSText(self.strings, @"refresh");
    if (current) {
        [self displayTransitions:[self.nearby transitionsAtDate:today]];
        NSDateFormatter *fmt = [NSDateFormatter new];
        fmt.dateFormat = HSText(self.strings, @"date");
        NSString *status = [self.nearby.state isEqual:@"ready"] ? HSText(self.strings, @"current") : HSText(self.strings, @"last");
        self.message.stringValue = [NSString stringWithFormat:HSText(self.strings, @"updated"), status,
                                    [fmt stringFromDate:self.nearby.updated]];
        return;
    }
    [self.sun sceneAtDate:today];
    NSDateComponents *day = [self.sun.calendar components:(NSCalendarUnitMonth | NSCalendarUnitDay) fromDate:today];
    NSArray *changes = self.sun.transitions;
    [self displayTransitions:changes];
    if (changes && here) {
        if ([self.nearby.state isEqual:@"pending"]) self.message.stringValue = HSText(self.strings, @"pending");
        else if ([self.nearby.state isEqual:@"denied"]) self.message.stringValue = HSText(self.strings, @"denied");
        else self.message.stringValue = HSText(self.strings, @"unavailable");
    } else if (changes) {
        NSString *source = self.sun.source == HSDaylightSystem ? HSText(self.strings, @"system") : HSText(self.strings, @"cache");
        self.message.stringValue = [NSString stringWithFormat:HSText(self.strings, @"hangzhou"),
            (long)day.month, (long)day.day, source];
    } else {
        self.message.stringValue = HSText(self.strings, @"fallback");
    }
}

- (void)reset:(id)sender {
    [self loadMode:0 times:HSDefaultTimes()];
    self.framing.state = NSControlStateValueOn;
}

- (void)save:(id)sender {
    if (![self.optionsPanel makeFirstResponder:nil]) return;
    NSMutableArray *values = [NSMutableArray array];
    for (NSDatePicker *picker in self.times) {
        NSInteger seconds = (NSInteger)round(picker.dateValue.timeIntervalSinceReferenceDate);
        [values addObject:@(((seconds % 86400 + 86400) % 86400) / 60)];
    }
    NSInteger mode = self.modePicker.selectedItem.tag;
    if (mode == HSManual && !HSValidTimes(values)) {
        self.message.textColor = NSColor.systemRedColor;
        self.message.stringValue = HSText(self.strings, @"order");
        return;
    }
    if (HSValidTimes(values)) [self.prefs setObject:values forKey:@"Minutes"];
    [self.prefs setBool:self.framing.state == NSControlStateValueOff forKey:@"LeftBias"];
    [self.prefs setInteger:mode forKey:@"Mode"];
    [self.prefs synchronize];
    [NSNotificationCenter.defaultCenter postNotificationName:self.optionsNotification object:nil];
    [self closePanel:NSModalResponseOK];
}

- (void)cancel:(id)sender { [self closePanel:NSModalResponseCancel]; }

- (void)closePanel:(NSModalResponse)response {
    [self.panelClock invalidate];
    NSWindow *parent = self.optionsPanel.sheetParent;
    if (parent) [parent endSheet:self.optionsPanel returnCode:response];
    else if (NSApp.modalWindow == self.optionsPanel) [NSApp stopModalWithCode:response];
    else [NSApp endSheet:self.optionsPanel returnCode:response];
    [self.optionsPanel orderOut:nil];
}
@end
