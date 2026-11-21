#import "SpriteLoader.h"
#include <mach-o/dyld.h>
#include <limits.h>

NSURL *assetURL(NSString *name) {
    char executable[PATH_MAX];
    uint32_t size = sizeof(executable);
    if (_NSGetExecutablePath(executable, &size) != 0) return nil;
    NSString *binary = [[NSString stringWithUTF8String:executable] stringByStandardizingPath];
    NSString *root = [[binary stringByDeletingLastPathComponent] stringByDeletingLastPathComponent];
    NSString *path = [[root stringByAppendingPathComponent:@"assets"] stringByAppendingPathComponent:name];
    return [NSURL fileURLWithPath:path];
}

NSImage *loadSprite(NSString *name) {
    NSURL *url = assetURL(name);
    return url ? [[NSImage alloc] initWithContentsOfURL:url] : nil;
}
