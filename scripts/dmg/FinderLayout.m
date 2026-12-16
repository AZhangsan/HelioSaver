#import <AppKit/AppKit.h>
#import <CoreServices/CoreServices.h>

extern BOOL writeLandscape(NSURL *file, NSSize size, CGFloat arrowY);

// Finder's icvp record stores a classic alias to the image on the mounted volume.
// Generate it after mounting so its volume ID and file IDs match this build.
static NSData *finderAlias(NSURL *file) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    FSRef ref;
    AliasHandle alias = NULL;
    if (FSPathMakeRef((const UInt8 *)file.fileSystemRepresentation, &ref, NULL) ||
        FSNewAlias(NULL, &ref, &alias)) return nil;
    NSData *data = [NSData dataWithBytes:*alias length:GetAliasSize(alias)];
    DisposeHandle((Handle)alias);
    return data;
#pragma clang diagnostic pop
}

static void putInt(NSMutableData *out, uint32_t value) {
    uint32_t big = CFSwapInt32HostToBig(value);
    [out appendBytes:&big length:4];
}

static NSData *plist(NSDictionary *values) {
    return [NSPropertyListSerialization dataWithPropertyList:values format:NSPropertyListBinaryFormat_v1_0
                                                     options:0 error:NULL];
}

static NSData *position(int x, int y) {
    NSMutableData *data = [NSMutableData data];
    putInt(data, x);
    putInt(data, y);
    putInt(data, UINT32_MAX);
    putInt(data, 0);
    return data;
}

static void item(NSMutableData *out, NSString *name, const char key[4], id value) {
    putInt(out, (uint32_t)name.length);
    [out appendData:[name dataUsingEncoding:NSUTF16BigEndianStringEncoding]];
    [out appendBytes:key length:4];
    if ([value isKindOfClass:NSNumber.class]) {
        [out appendBytes:"long" length:4];
        putInt(out, [value unsignedIntValue]);
    } else {
        [out appendBytes:"blob" length:4];
        putInt(out, (uint32_t)[value length]);
        [out appendData:value];
    }
}

// A small read-only .DS_Store needs one leaf. Offsets in Bud1 exclude the
// leading four-byte version. Blocks 0, 1 and 2 are the allocator, tree and leaf.
static NSData *finderStore(NSData *records, uint32_t count) {
    if (records.length + 8 > 4096) return nil;
    NSMutableData *out = [NSMutableData data];
    putInt(out, 1);
    [out appendBytes:"Bud1" length:4];
    putInt(out, 2048); putInt(out, 2048); putInt(out, 2048);
    out.length = 4 + 32;
    putInt(out, 2); putInt(out, 0); putInt(out, count); putInt(out, 1); putInt(out, 4096);

    out.length = 4 + 2048;
    putInt(out, 3); putInt(out, 0);
    putInt(out, 2048 | 11); putInt(out, 32 | 5); putInt(out, 8192 | 13);
    out.length = 4 + 2048 + 8 + 256*4;
    putInt(out, 1);
    [out appendBytes:"\004DSDB" length:5];
    putInt(out, 1);
    for (unsigned power = 0; power < 32; power++) {
        BOOL available = power >= 6 && power <= 30 && power != 11 && power != 13;
        putInt(out, available ? 1 : 0);
        if (available) putInt(out, 1u << power);
    }
    out.length = 4 + 8192;
    putInt(out, 0); putInt(out, count);
    [out appendData:records];
    out.length = 4 + 16384;
    return out;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc != 2) return 1;
        NSURL *root = [NSURL fileURLWithPath:@(argv[1]) isDirectory:YES];
        NSURL *image = [root URLByAppendingPathComponent:@".background/HelioSaver.tiff"];
        // Finder includes the title, status and path bars in the saved window bounds.
        NSSize size = NSMakeSize(720, 510);
        int centerY = 198;
        if (!writeLandscape(image, size, centerY)) return 2;
        NSData *alias = finderAlias(image);
        if (!alias) return 3;
        NSData *window = plist(@{
            @"WindowBounds":NSStringFromRect(NSMakeRect(180, 120, size.width, size.height)),
            @"ShowStatusBar":@NO, @"ShowPathbar":@NO, @"ShowToolbar":@NO, @"ShowTabView":@NO,
            @"ShowSidebar":@NO, @"ContainerShowSidebar":@NO, @"SidebarWidth":@0
        });
        NSData *icons = plist(@{
            @"viewOptionsVersion":@1, @"backgroundType":@2, @"backgroundImageAlias":alias,
            @"backgroundColorRed":@1.0, @"backgroundColorGreen":@1.0, @"backgroundColorBlue":@1.0,
            @"arrangeBy":@"none", @"gridOffsetX":@0.0, @"gridOffsetY":@0.0, @"gridSpacing":@100.0,
            @"scrollPositionX":@0.0, @"scrollPositionY":@0.0, @"iconSize":@104.0, @"textSize":@13.0,
            @"labelOnBottom":@YES, @"showItemInfo":@NO, @"showIconPreview":@YES
        });
        if (!window || !icons) return 4;
        NSMutableData *records = [NSMutableData data];
        item(records, @".", "bwsp", window);
        item(records, @".", "icvp", icons);
        item(records, @".", "vSrn", @1);
        item(records, @"Applications", "Iloc", position(542, centerY));
        item(records, @"HelioSaver.app", "Iloc", position(178, centerY));
        NSURL *store = [root URLByAppendingPathComponent:@".DS_Store"];
        return [finderStore(records, 5) writeToURL:store atomically:YES] ? 0 : 5;
    }
}
