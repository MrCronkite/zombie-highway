#import <Cocoa/Cocoa.h>

// Загружает PNG из assets рядом с папкой сборки.
NSImage *loadSprite(NSString *name);

// Общий путь к файлу внутри assets.
NSURL *assetURL(NSString *name);
