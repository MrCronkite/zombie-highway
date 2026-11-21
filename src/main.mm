#import <Cocoa/Cocoa.h>
#include <algorithm>
#include <cmath>
#include <random>
#include <vector>

// Игровой мир и правила написаны на C++; Cocoa нужен только для окна и рисования.
struct Zombie { float x, y, speed; };
struct Game {
    float carX = 400, distance = 0, spawn = 0;
    int score = 0;
    bool left = false, right = false;
    std::vector<Zombie> zombies;
    std::mt19937 random{std::random_device{}()};

    void update(float dt) {
        dt = std::min(dt, 0.05f);
        carX = std::clamp(carX + (right - left) * 320.f * dt, 210.f, 590.f);
        distance += 240.f * dt;
        spawn -= dt;
        if (spawn <= 0) {
            std::uniform_real_distribution<float> lane(225, 575);
            zombies.push_back({lane(random), 650, 120});
            spawn = 0.85f;
        }
        for (auto &z : zombies) z.y -= z.speed * dt;
        for (auto it = zombies.begin(); it != zombies.end();) {
            if (std::abs(it->x - carX) < 35 && std::abs(it->y - 105) < 52) {
                ++score;
                it = zombies.erase(it);
            } else if (it->y < -40) it = zombies.erase(it);
            else ++it;
        }
    }
};

static void rect(CGContextRef c, CGFloat x, CGFloat y, CGFloat w, CGFloat h, CGFloat r, CGFloat g, CGFloat b) {
    CGContextSetRGBFillColor(c, r, g, b, 1);
    CGContextFillRect(c, CGRectMake(x, y, w, h));
}
static void circle(CGContextRef c, CGFloat x, CGFloat y, CGFloat radius, CGFloat r, CGFloat g, CGFloat b) {
    CGContextSetRGBFillColor(c, r, g, b, 1);
    CGContextFillEllipseInRect(c, CGRectMake(x-radius, y-radius, radius*2, radius*2));
}

@interface GameView : NSView {
    Game game;
    NSTimer *timer;
    CFTimeInterval lastTime;
}
@end
@implementation GameView
- (BOOL)acceptsFirstResponder { return YES; }
- (instancetype)initWithFrame:(NSRect)frame {
    if ((self = [super initWithFrame:frame])) {
        lastTime = CACurrentMediaTime();
        timer = [NSTimer scheduledTimerWithTimeInterval:1.0/60 target:self selector:@selector(tick:) userInfo:nil repeats:YES];
    }
    return self;
}
- (void)tick:(NSTimer *)sender {
    CFTimeInterval now = CACurrentMediaTime();
    game.update((float)(now - lastTime)); lastTime = now;
    [self setNeedsDisplay:YES];
}
- (void)keyDown:(NSEvent *)event {
    if (event.keyCode == 123 || event.keyCode == 0) game.left = true;
    if (event.keyCode == 124 || event.keyCode == 2) game.right = true;
}
- (void)keyUp:(NSEvent *)event {
    if (event.keyCode == 123 || event.keyCode == 0) game.left = false;
    if (event.keyCode == 124 || event.keyCode == 2) game.right = false;
}
- (void)viewDidMoveToWindow {
    [super viewDidMoveToWindow];
    if (!self.window) { game.left = false; game.right = false; }
}
- (void)drawRect:(NSRect)dirtyRect {
    CGContextRef c = NSGraphicsContext.currentContext.CGContext;
    CGContextSaveGState(c);
    CGContextScaleCTM(c, self.bounds.size.width / 800.0, self.bounds.size.height / 600.0);
    rect(c, 0, 0, 800, 600, .20, .33, .18);
    rect(c, 180, 0, 440, 600, .18, .19, .20);
    rect(c, 190, 0, 5, 600, .85, .80, .55);
    rect(c, 605, 0, 5, 600, .85, .80, .55);
    for (int y = -100; y < 700; y += 100)
        rect(c, 396, y - std::fmod(game.distance, 100.f), 8, 55, .84, .82, .72);
    for (const auto &z : game.zombies) {
        rect(c, z.x-21, z.y-3, 42, 9, .40, .55, .29);
        rect(c, z.x-13, z.y-23, 26, 35, .32, .40, .23);
        circle(c, z.x, z.y+19, 14, .51, .66, .37);
        circle(c, z.x-5, z.y+20, 2, .12, .12, .10);
        circle(c, z.x+5, z.y+20, 2, .12, .12, .10);
    }
    float x = game.carX;
    rect(c, x-30, 65, 60, 80, .68, .10, .09);
    rect(c, x-24, 82, 48, 37, .85, .18, .12);
    rect(c, x-21, 109, 42, 13, .43, .72, .79);
    rect(c, x-35, 74, 7, 22, .07, .07, .07);
    rect(c, x+28, 74, 7, 22, .07, .07, .07);
    rect(c, x-35, 119, 7, 22, .07, .07, .07);
    rect(c, x+28, 119, 7, 22, .07, .07, .07);
    rect(c, x-23, 139, 12, 5, 1, .91, .52);
    rect(c, x+11, 139, 12, 5, 1, .91, .52);
    CGContextRestoreGState(c);
    NSDictionary *style = @{NSFontAttributeName: [NSFont boldSystemFontOfSize:20], NSForegroundColorAttributeName: NSColor.whiteColor};
    [[NSString stringWithFormat:@"Зомби: %d", game.score] drawAtPoint:NSMakePoint(20, self.bounds.size.height-42) withAttributes:style];
    NSDictionary *hint = @{NSFontAttributeName: [NSFont systemFontOfSize:13], NSForegroundColorAttributeName: NSColor.whiteColor};
    [@"← → или A / D" drawAtPoint:NSMakePoint(20, 20) withAttributes:hint];
}
@end

@interface AppDelegate : NSObject <NSApplicationDelegate>
@property(strong) NSWindow *window;
@end
@implementation AppDelegate
- (void)applicationDidFinishLaunching:(NSNotification *)note {
    NSRect frame = NSMakeRect(0, 0, 800, 600);
    self.window = [[NSWindow alloc] initWithContentRect:frame styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable) backing:NSBackingStoreBuffered defer:NO];
    self.window.title = @"Zombie Highway";
    GameView *view = [[GameView alloc] initWithFrame:frame];
    self.window.contentView = view;
    [self.window center]; [self.window makeKeyAndOrderFront:nil]; [self.window makeFirstResponder:view];
    [NSApp activateIgnoringOtherApps:YES];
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
