#import "SpriteLoader.h"
#include <mach-o/dyld.h>
#include <limits.h>
#import <ImageIO/ImageIO.h>

NSURL *assetURL(NSString *name) {
    // В .app ресурсы лежат внутри пакета; консольная сборка использует соседнюю папку assets.
    NSBundle *bundle = [NSBundle mainBundle];
    if ([[[bundle bundlePath] pathExtension].lowercaseString isEqualToString:@"app"] && bundle.resourceURL) {
        return [[[bundle.resourceURL URLByAppendingPathComponent:@"assets" isDirectory:YES] URLByAppendingPathComponent:name] absoluteURL];
    }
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
    if (!url) return nil;
    CGImageSourceRef source = CGImageSourceCreateWithURL((__bridge CFURLRef)url, NULL);
    if (!source) return nil;

    // Уменьшаем маленькие спрайты один раз при загрузке, а не в каждом кадре.
    // Дорога остаётся большой; остальные размеры учитывают экран Retina.
    NSInteger maxPixels = 384;
    if ([name hasPrefix:@"road"] || [name isEqualToString:@"menu_background.png"]) maxPixels = 2048;
    else if ([name isEqualToString:@"laser_beam.png"]) maxPixels = 1024;
    else if ([name isEqualToString:@"bullet.png"]) maxPixels = 128;
    else if ([name hasPrefix:@"flame_"]) maxPixels = 256;
    NSDictionary *options = @{
        (__bridge NSString *)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
        (__bridge NSString *)kCGImageSourceThumbnailMaxPixelSize: @(maxPixels),
        (__bridge NSString *)kCGImageSourceShouldCacheImmediately: @YES
    };
    CGImageRef image = CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef)options);
    CFRelease(source);
    if (!image) return nil;
    NSImage *sprite = [[NSImage alloc] initWithCGImage:image size:NSMakeSize(CGImageGetWidth(image), CGImageGetHeight(image))];
    CGImageRelease(image);
    return sprite;
}
