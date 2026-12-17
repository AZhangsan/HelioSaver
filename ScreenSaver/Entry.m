#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <objc/runtime.h>

// A host can load several savers in one process. Reuse the renderer for this
// build, but give each wallpaper a distinct principal class.
__attribute__((constructor)) static void registerSaver(void) {
    @autoreleasepool {
        Dl_info image;
        if (!dladdr((void *)&registerSaver, &image)) return;
        NSURL *url = [NSURL fileURLWithPath:@(image.dli_fname)];
        for (int i = 0; i < 3; i++) url = url.URLByDeletingLastPathComponent;
        NSBundle *bundle = [NSBundle bundleWithURL:url];
        NSString *name = bundle.infoDictionary[@"NSPrincipalClass"];
        if (!name.length || NSClassFromString(name)) return;

        NSString *rendererName = bundle.infoDictionary[@"HSRendererClass"];
        if (!rendererName.length) return;
        Class base = NSClassFromString(rendererName);
        if (!base) {
            NSURL *renderer = [bundle.privateFrameworksURL URLByAppendingPathComponent:@"libHelioRenderer.dylib"];
            if (!dlopen(renderer.fileSystemRepresentation, RTLD_NOW | RTLD_LOCAL)) {
                NSLog(@"HelioSaver renderer failed to load %s", dlerror());
                return;
            }
            base = NSClassFromString(rendererName);
        }
        if (!base) return;
        Class cls = objc_allocateClassPair(base, name.UTF8String, 0);
        if (!cls) return;
        IMP getBundle = imp_implementationWithBlock(^NSBundle *(id _) { return bundle; });
        class_addMethod(cls, @selector(saverBundle), getBundle, "@@:");
        class_addMethod(object_getClass(cls), @selector(saverBundle), getBundle, "@@:");
        objc_registerClassPair(cls);
    }
}
