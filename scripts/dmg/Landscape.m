#import <AppKit/AppKit.h>

// All measurements are Finder points, with the origin at the top left.
static NSColor *RGB(unsigned hex, CGFloat alpha) {
    return [NSColor colorWithSRGBRed:(hex >> 16) / 255.0 green:((hex >> 8) & 255) / 255.0
                               blue:(hex & 255) / 255.0 alpha:alpha];
}

static void line(NSPoint start, NSPoint end, CGFloat width, NSColor *color) {
    NSBezierPath *path = [NSBezierPath bezierPath];
    path.lineWidth = width;
    path.lineCapStyle = NSLineCapStyleRound;
    [path moveToPoint:start];
    [path lineToPoint:end];
    [color setStroke];
    [path stroke];
}

static void oval(NSRect rect, NSColor *fill) {
    [fill setFill];
    [[NSBezierPath bezierPathWithOvalInRect:rect] fill];
}

static void label(NSString *title, CGFloat y, CGFloat size, NSFontWeight weight, NSColor *color) {
    NSDictionary *attrs = @{NSFontAttributeName:[NSFont systemFontOfSize:size weight:weight],
                            NSForegroundColorAttributeName:color};
    NSSize box = [title sizeWithAttributes:attrs];
    [title drawAtPoint:NSMakePoint(360 - box.width / 2, y) withAttributes:attrs];
}

// A fixed seed gives the stars and reflections the same positions at both scales.
static uint32_t seed;
static CGFloat randomUnit(void) {
    seed = seed * 1664525u + 1013904223u;
    return (seed >> 8) / 16777216.0;
}

static void sky(void) {
    NSGradient *sky = [[NSGradient alloc] initWithColorsAndLocations:
        RGB(0x191c51, 1), 0.0, RGB(0x514883, 1), 0.23, RGB(0xb4779d, 1), 0.52,
        RGB(0xffbc95, 1), 0.80, RGB(0xffda9d, 1), 1.0, nil];
    [sky drawFromPoint:NSMakePoint(0, 0) toPoint:NSMakePoint(0, 350) options:0];
    for (int i = 0; i < 145; i++) {
        CGFloat x = randomUnit() * 720, y = randomUnit() * 173;
        if (fabs(x - 360) < 170) continue;
        CGFloat r = 0.4 + randomUnit() * 1.2;
        oval(NSMakeRect(x, y, r, r), RGB(0xfffaff, 0.25 + randomUnit() * 0.6));
    }
    for (NSValue *point in @[[NSValue valueWithPoint:NSMakePoint(114, 67)],
                             [NSValue valueWithPoint:NSMakePoint(562, 42)],
                             [NSValue valueWithPoint:NSMakePoint(642, 113)]]) {
        NSPoint p = point.pointValue;
        for (int j = 0; j < 2; j++) {
            CGFloat dx = j ? 0 : 2.8, dy = j ? 3.6 : 0;
            line(NSMakePoint(p.x - dx, p.y - dy), NSMakePoint(p.x + dx, p.y + dy), 0.85, RGB(0xfff4e2, 0.86));
        }
    }
    NSPoint sun = NSMakePoint(360, 327);
    NSGradient *glow = [[NSGradient alloc] initWithStartingColor:RGB(0xffecaf, 0.92)
                                                    endingColor:RGB(0xffc694, 0)];
    [glow drawFromCenter:sun radius:28 toCenter:sun radius:239 options:0];
    oval(NSMakeRect(314, 281, 92, 92), RGB(0xfff6cf, 1));
}

static void ridge(unsigned color, const CGFloat heights[], int count, CGFloat left, CGFloat width, CGFloat base) {
    NSBezierPath *path = [NSBezierPath bezierPath];
    [path moveToPoint:NSMakePoint(left, base)];
    for (int i = 0; i < count - 1; i++) {
        for (int j = 0; j < 10; j++) {
            CGFloat t = j / 10.0, x = left + (i + t) * width / (count - 1);
            CGFloat y = heights[i] * (1-t) + heights[i+1] * t + (randomUnit() - 0.5) * 1.9;
            [path lineToPoint:NSMakePoint(x, y)];
        }
    }
    [path lineToPoint:NSMakePoint(left + width, heights[count-1])];
    [path lineToPoint:NSMakePoint(left + width, base)];
    [path closePath];
    [RGB(color, 1) setFill];
    [path fill];
}

static void lake(CGFloat bottom) {
    NSGradient *lake = [[NSGradient alloc] initWithColorsAndLocations:
        RGB(0xfca992, 1), 0.0, RGB(0xb780a0, 1), 0.35, RGB(0x493e7c, 1), 1.0, nil];
    [lake drawFromPoint:NSMakePoint(0, 342) toPoint:NSMakePoint(0, bottom) options:0];
    for (int i = 0; i < 580; i++) {
        CGFloat x = randomUnit() * 720, y = 343 + randomUnit() * (bottom - 343);
        line(NSMakePoint(x, y), NSMakePoint(x + randomUnit()*38, y), 0.6 + randomUnit(),
             RGB(i % 3 ? 0xfcd1b8 : 0x514a89, 0.06 + randomUnit()*0.19));
    }
    for (int i = 0; i < 155; i++) {
        CGFloat t = randomUnit(), y = 342 + t * 111;
        CGFloat x = 360 + (randomUnit() - 0.5) * (82 - t * 46);
        CGFloat width = 3 + randomUnit() * (56 - t * 34);
        line(NSMakePoint(x - width/2, y), NSMakePoint(x + width/2, y),
             0.6 + randomUnit()*1.4, RGB(0xfff1b7, (1-t) * 0.72));
    }
}

static void landscape(CGFloat bottom) {
    ridge(0xe19694, (CGFloat[]){272,288,279,305,312,303,316,323,331,328,335,339,336,331,
          327,319,322,306,310,297,290,277,263}, 23, 0, 720, 344);
    lake(bottom);
    ridge(0xb06c91, (CGFloat[]){255,266,293,301,314,311,323,329,340,345}, 10, 0, 312, 347);
    ridge(0xa0618b, (CGFloat[]){346,337,335,328,308,298,306,280,273,260,244}, 11, 411, 309, 348);
    ridge(0x704f85, (CGFloat[]){292,304,312,320,334,331,348,361,364}, 9, 0, 281, 365);
    ridge(0x624983, (CGFloat[]){356,351,344,326,323,304,293,276}, 8, 482, 238, 357);
    ridge(0x473870, (CGFloat[]){314,327,345,357,364,377,390}, 7, 0, 256, 391);
    ridge(0x3b3468, (CGFloat[]){383,375,368,362,350,342,324,311,290}, 9, 425, 295, 384);
    for (int side = 0; side < 2; side++) {
        for (int i = 0; i < 110; i++) {
            CGFloat t = randomUnit();
            CGFloat x = side ? 720 - t*255 : t*274;
            CGFloat y = (side ? 352 : 368) + t*101 + sin(t*15)*4;
            CGFloat height = (13 + randomUnit()*48) * (1 - t*0.85);
            [RGB(0x242553, 1) setFill];
            for (int j = 0; j < 5; j++) {
                CGFloat r = height * (0.065 + 0.017*j);
                CGFloat top = y - height + j*height*0.16;
                NSBezierPath *pine = [NSBezierPath bezierPath];
                [pine moveToPoint:NSMakePoint(x, top)];
                [pine lineToPoint:NSMakePoint(x-r, top+height*0.4)];
                [pine lineToPoint:NSMakePoint(x, top+height*0.35)];
                [pine lineToPoint:NSMakePoint(x+r, top+height*0.4)];
                [pine fill];
            }
        }
    }
    ridge(0x242553, (CGFloat[]){360,372,375,395,402,420,429,445,461,482,510}, 11, 0, 346, bottom);
    ridge(0x242553, (CGFloat[]){510,480,466,439,426,400,390,378,366,344,341}, 11, 373, 347, bottom);
}

static NSBitmapImageRep *render(int scale, NSSize size, CGFloat arrowY) {
    seed = 418;
    NSBitmapImageRep *bitmap = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
        pixelsWide:size.width*scale pixelsHigh:size.height*scale bitsPerSample:8 samplesPerPixel:4
        hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext *context = [NSGraphicsContext graphicsContextWithBitmapImageRep:bitmap];
    if (!context) return nil;
    CGContextRef cg = context.CGContext;
    CGContextTranslateCTM(cg, 0, size.height*scale);
    CGContextScaleCTM(cg, scale, -scale);
    NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithCGContext:cg flipped:YES];
    sky();
    landscape(size.height);
    label(@"HelioSaver", 23, 35, NSFontWeightSemibold, NSColor.whiteColor);
    label(@"将 HelioSaver 拖入「应用程序」", 75, 16, NSFontWeightMedium, NSColor.whiteColor);
    label(@"Drag HelioSaver to Applications to install.", 101, 13, NSFontWeightRegular, RGB(0xfff5fd, 0.9));
    [NSGraphicsContext saveGraphicsState];
    CGContextSetShadowWithColor(cg, CGSizeMake(0, -1), 4, RGB(0x763854, 0.38).CGColor);
    for (int i = 0; i < 4; i++) {
        oval(NSMakeRect(305 + i*11, arrowY-2, 4, 4), RGB(0xfff9ea, 0.25 + i * 0.18));
    }
    NSColor *ivory = RGB(0xfff9ea, 1);
    line(NSMakePoint(351, arrowY), NSMakePoint(411, arrowY), 4, ivory);
    line(NSMakePoint(396, arrowY-15), NSMakePoint(411, arrowY), 4, ivory);
    line(NSMakePoint(396, arrowY+15), NSMakePoint(411, arrowY), 4, ivory);
    [NSGraphicsContext restoreGraphicsState];
    [NSGraphicsContext restoreGraphicsState];
    bitmap.size = size;
    return bitmap;
}

BOOL writeLandscape(NSURL *file, NSSize size, CGFloat arrowY) {
    NSBitmapImageRep *normal = render(1, size, arrowY);
    NSBitmapImageRep *retina = render(2, size, arrowY);
    if (!normal || !retina) return NO;
    NSArray *reps = @[normal, retina];
    NSData *data = [NSBitmapImageRep TIFFRepresentationOfImageRepsInArray:reps
                                                          usingCompression:NSTIFFCompressionLZW factor:0];
    return [data writeToURL:file atomically:YES];
}
