#import <Foundation/Foundation.h>
#import <ImageIO/ImageIO.h>
int main(int argc, const char *argv[]) { @autoreleasepool {
    if (argc != 2) return 1;
    NSURL *url = [NSURL fileURLWithPath:@(argv[1])];
    CGImageSourceRef image = CGImageSourceCreateWithURL((__bridge CFURLRef)url,NULL);
    if (!image) return 1;
    size_t count = CGImageSourceGetCount(image);
    BOOL heic = [(__bridge NSString *)CGImageSourceGetType(image) hasPrefix:@"public.heic"];
    CFRelease(image);
    if (!heic || count < 1) return 1;
    printf("%zu\n",count);
    return 0;
}}
