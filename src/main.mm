#import <Cocoa/Cocoa.h>
#import "GameView.h"

@interface AppDelegate : NSObject <NSApplicationDelegate>
@property(strong) NSWindow *window;
@end
@implementation AppDelegate
- (void)applicationDidFinishLaunching:(NSNotification *)note {
    NSMenu *menu = [[NSMenu alloc] init];
    NSMenuItem *appItem = [[NSMenuItem alloc] init];
    NSMenu *appMenu = [[NSMenu alloc] initWithTitle:@"Zombie Highway"];
    [appMenu addItemWithTitle:@"Выйти из Zombie Highway" action:@selector(terminate:) keyEquivalent:@"q"];
    appItem.submenu = appMenu;
    [menu addItem:appItem];
    NSMenuItem *viewItem = [[NSMenuItem alloc] init];
    NSMenu *viewMenu = [[NSMenu alloc] initWithTitle:@"Вид"];
    NSMenuItem *fullscreen = [viewMenu addItemWithTitle:@"Полноэкранный режим"
                                                action:@selector(toggleFullScreen:) keyEquivalent:@"f"];
    fullscreen.keyEquivalentModifierMask = NSEventModifierFlagControl | NSEventModifierFlagCommand;
    viewItem.submenu = viewMenu;
    [menu addItem:viewItem];
    NSApp.mainMenu = menu;

    NSScreen *screen = NSScreen.mainScreen;
    CGFloat scale = screen ? MIN(1.5, MIN((NSWidth(screen.visibleFrame)-40)/800,
                                         (NSHeight(screen.visibleFrame)-64)/600)) : 1.5;
    NSRect frame = NSMakeRect(0,0,800*scale,600*scale);
    self.window = [[NSWindow alloc] initWithContentRect:frame styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable) backing:NSBackingStoreBuffered defer:NO];
    self.window.title = @"Zombie Highway";
    self.window.collectionBehavior |= NSWindowCollectionBehaviorFullScreenPrimary;
    GameView *view = [[GameView alloc] initWithFrame:frame];
    self.window.contentView = view;
    [self.window center]; [self.window makeKeyAndOrderFront:nil]; [self.window makeFirstResponder:view];
    [NSApp activateIgnoringOtherApps:YES];
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!(self.window.styleMask & NSWindowStyleMaskFullScreen))
            [self.window toggleFullScreen:nil];
    });
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender { return YES; }
@end
int main() {
    @autoreleasepool {
        NSApplication *app = [NSApplication sharedApplication];
        [app setActivationPolicy:NSApplicationActivationPolicyRegular];
        AppDelegate *delegate = [AppDelegate new]; app.delegate = delegate;
        [app run];
    }
}
