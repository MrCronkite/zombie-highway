#import "GameView.h"
#import "SpriteLoader.h"
#import "Audio.h"
#include "Game.hpp"
#include "AnimatedMesh.hpp"
#include <algorithm>
#include "ChaseRoad.hpp"
#include "BloodImpact.hpp"
#include "CasingVFX.hpp"
#include "FlameVFX.hpp"
#include "RoadDepth.hpp"

static const NSRect gameBounds = {{0,0},{800,600}};

static NSRect gameViewport(NSRect bounds) {
    CGFloat scale = std::min(NSWidth(bounds)/NSWidth(gameBounds), NSHeight(bounds)/NSHeight(gameBounds));
    CGFloat width = NSWidth(gameBounds)*scale, height = NSHeight(gameBounds)*scale;
    return NSMakeRect(NSMidX(bounds)-width/2,NSMidY(bounds)-height/2,width,height);
}

static void rect(CGContextRef c, CGFloat x, CGFloat y, CGFloat w, CGFloat h, CGFloat r, CGFloat g, CGFloat b) {
    CGContextSetRGBFillColor(c, r, g, b, 1);
    CGContextFillRect(c, CGRectMake(x, y, w, h));
}
static void circle(CGContextRef c, CGFloat x, CGFloat y, CGFloat radius, CGFloat r, CGFloat g, CGFloat b) {
    CGContextSetRGBFillColor(c, r, g, b, 1);
    CGContextFillEllipseInRect(c, CGRectMake(x-radius, y-radius, radius*2, radius*2));
}

static CGImageRef createMeshImage(const unsigned char *modelPixels, int side) {
    CFDataRef data = CFDataCreate(nullptr, modelPixels, side * side * 4);
    CGDataProviderRef provider = CGDataProviderCreateWithCFData(data);
    CGColorSpaceRef rgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGImageRef image = CGImageCreate(side, side, 8, 32, side * 4, rgb,
        kCGImageAlphaPremultipliedLast, provider, nullptr, true, kCGRenderingIntentDefault);
    CGColorSpaceRelease(rgb);
    CGDataProviderRelease(provider);
    CFRelease(data);
    return image;
}

static NSImage *makeBodyImage(AnimatedMesh &mesh) {
    constexpr int resolution = AnimatedMesh::size;
    const auto *pixels = mesh.render(0,0,resolution,1.52f);
    if (!pixels) return nil;
    CGImageRef image = createMeshImage(pixels,resolution);
    NSImage *body = [[NSImage alloc] initWithCGImage:image size:NSMakeSize(58,58)];
    CGImageRelease(image);
    return body;
}

static void drawTracer(CGContextRef c, const Tracer &trace, ChaseCamera camera, float recoil) {
    const float life = std::clamp(trace.time / Tracer::duration, 0.f, 1.f);
    const float x = camera.x(trace.carX,100) + trace.laneOffset * (17.75f / 12.f);
    const float y = camera.screenY(100) + 104 - recoil;
    const float endX = camera.x(trace.carX + trace.laneOffset,trace.endY);
    const float endY = std::max(y + 8, camera.screenY(trace.endY) + 12 * camera.scale(trace.endY));
    const float age = Tracer::duration - trace.time;
    const float flight = .065f + .035f * std::clamp((trace.endY-155.f)/1000.f,0.f,1.f);
    const float position = std::clamp(age / flight,0.f,1.f);
    const float after = std::clamp((age-flight)/(Tracer::duration-flight),0.f,1.f);
    const float dx = endX-x, dy = endY-y;
    const float distance = std::hypot(dx,dy);
    const float head = distance * position;
    const float tail = std::min(head, (29.f+27.f*(1-position))*(1-after));

    CGContextSaveGState(c);
    CGContextSetBlendMode(c,kCGBlendModePlusLighter);
    CGContextSaveGState(c);
    CGContextTranslateCTM(c,x,y);
    CGContextRotateCTM(c,std::atan2(dy,dx));
    if (tail > .75f) {
        const float thickness = (1.45f-.50f*position)*(1-.8f*after);
        // Хвост расширяется у головки и постепенно теряет цвет к заднему краю.
        static NSGradient *ember = [[NSGradient alloc] initWithColorsAndLocations:
            [NSColor colorWithCalibratedRed:1 green:.20 blue:.025 alpha:0], 0.,
            [NSColor colorWithCalibratedRed:1 green:.33 blue:.08 alpha:.28], .48,
            [NSColor colorWithCalibratedRed:1 green:.75 blue:.36 alpha:.82], 1., nil];
        CGContextSetAlpha(c,1-after);
        CGContextSetRGBFillColor(c,1,.29,.035,.23);
        CGContextFillEllipseInRect(c,CGRectMake(head-tail,-thickness*2.7,tail+2,thickness*5.4));
        CGContextBeginPath(c);
        CGContextMoveToPoint(c,head-tail,0);
        CGContextAddLineToPoint(c,head-tail*.25,-thickness);
        CGContextAddLineToPoint(c,head+1,-thickness*.63);
        CGContextAddLineToPoint(c,head+1,thickness*.63);
        CGContextAddLineToPoint(c,head-tail*.25,thickness);
        CGContextClosePath(c);
        CGContextClip(c);
        [ember drawFromPoint:NSMakePoint(head-tail,0) toPoint:NSMakePoint(head+1,0) options:0];
    }
    CGContextRestoreGState(c);
    if (age <= flight) {
        CGContextSaveGState(c);
        CGContextTranslateCTM(c,x+dx*position,y+dy*position);
        CGContextRotateCTM(c,std::atan2(dy,dx));
        float size = 1.f-.35f*position;
        CGContextSetRGBFillColor(c,1,.38,.07,.45);
        CGContextFillEllipseInRect(c,CGRectMake(-5*size,-2*size,9*size,4*size));
        CGContextSetRGBFillColor(c,1,.94,.72,.92);
        CGContextFillEllipseInRect(c,CGRectMake(-3*size,-.88f*size,5*size,1.76f*size));
        CGContextRestoreGState(c);
    }

    const float flash = std::max(0.f, 2 * life - 1);
    CGContextSetRGBFillColor(c,1,.41,.06,.36f*flash);
    CGContextFillEllipseInRect(c,CGRectMake(x-9*flash,y-6*flash,18*flash,18*flash));
    CGContextSetRGBFillColor(c,1,.94,.70,flash);
    CGContextFillEllipseInRect(c,CGRectMake(x-3*flash,y-3*flash,6*flash,10*flash));
    if (trace.hit && age >= flight) {
        const float travel = 4 + 16 * after;
        CGContextSetRGBStrokeColor(c,1,.63,.24,1-after);
        CGContextSetLineWidth(c,1.15);
        for (int i = 0; i < 6; ++i) {
            float angle = .52f + 1.047f*i;
            float sx = std::cos(angle), sy = std::sin(angle);
            CGContextMoveToPoint(c,endX+sx*(travel-4),endY+sy*(travel-4));
            CGContextAddLineToPoint(c,endX+sx*travel,endY+sy*travel);
        }
        CGContextStrokePath(c);
    }
    CGContextRestoreGState(c);
}

// Локальная система координат объекта включает перспективный размер и положение.
struct ProjectObject {
    CGContextRef context;
    ProjectObject(CGContextRef c, ChaseCamera camera, float x, float y) : context(c) {
        CGContextSaveGState(c);
        CGContextTranslateCTM(c, camera.x(x,y), camera.screenY(y));
        CGContextScaleCTM(c, camera.scale(y), camera.scale(y));
        CGContextTranslateCTM(c,-x,-y);
    }
    ~ProjectObject() { CGContextRestoreGState(context); }
};

// Карточки мастерской используют одну сетку для отрисовки и обработки нажатий.
static NSRect cardRect(int index) {
    return NSMakeRect(85 + (index % 2) * 320, 367 - (index / 2) * 100, 310, 88);
}
static void drawCard(int index, NSString *symbol, NSString *name, NSString *detail, NSString *price, BOOL available) {
    NSRect box = cardRect(index);
    NSBezierPath *shape = [NSBezierPath bezierPathWithRoundedRect:box xRadius:12 yRadius:12];
    [[NSColor colorWithCalibratedRed:.13 green:.16 blue:.18 alpha:1] setFill]; [shape fill];
    [[NSColor colorWithCalibratedWhite:.30 alpha:1] setStroke]; [shape setLineWidth:1]; [shape stroke];
    NSImage *icon = [NSImage imageWithSystemSymbolName:symbol accessibilityDescription:name];
    if (icon) [icon drawInRect:NSMakeRect(box.origin.x+16, box.origin.y+43, 26, 26)];
    NSDictionary *title = @{NSFontAttributeName:[NSFont boldSystemFontOfSize:16], NSForegroundColorAttributeName:NSColor.whiteColor};
    NSDictionary *small = @{NSFontAttributeName:[NSFont systemFontOfSize:12], NSForegroundColorAttributeName:[NSColor colorWithCalibratedWhite:.73 alpha:1]};
    NSDictionary *cost = @{NSFontAttributeName:[NSFont boldSystemFontOfSize:13], NSForegroundColorAttributeName:available ? [NSColor colorWithCalibratedRed:1 green:.76 blue:.3 alpha:1] : [NSColor colorWithCalibratedWhite:.55 alpha:1]};
    [name drawAtPoint:NSMakePoint(box.origin.x+51, box.origin.y+53) withAttributes:title];
    [detail drawAtPoint:NSMakePoint(box.origin.x+16, box.origin.y+29) withAttributes:small];
    [price drawAtPoint:NSMakePoint(box.origin.x+16, box.origin.y+9) withAttributes:cost];
}

static NSRect resetSkillsRect() { return NSMakeRect(85, 40, 250, 37); }
static NSString *const skillsKey = @"ZombieHighwayMachineSkills";
static NSRect skillRect(int index) { return NSMakeRect(85 + (index % 2)*320, 389 - (index/2)*68, 310, 62); }
static void drawSkill(int index, NSString *iconName, NSString *name, NSString *detail, int level, int maxLevel, int points, BOOL unlocked) {
    NSRect box = skillRect(index);
    [[NSColor colorWithCalibratedRed:.13 green:.16 blue:.18 alpha:1] setFill];
    [[NSBezierPath bezierPathWithRoundedRect:box xRadius:9 yRadius:9] fill];
    NSImage *icon = [NSImage imageWithSystemSymbolName:unlocked ? iconName : @"lock.fill" accessibilityDescription:name];
    if (icon) [icon drawInRect:NSMakeRect(box.origin.x+12,box.origin.y+30,20,20)];
    NSDictionary *title = @{NSFontAttributeName:[NSFont boldSystemFontOfSize:14], NSForegroundColorAttributeName:NSColor.whiteColor};
    NSDictionary *small = @{NSFontAttributeName:[NSFont systemFontOfSize:11], NSForegroundColorAttributeName:[NSColor colorWithCalibratedWhite:.75 alpha:1]};
    NSDictionary *badge = @{NSFontAttributeName:[NSFont boldSystemFontOfSize:11], NSForegroundColorAttributeName:level >= maxLevel ? NSColor.grayColor : (points > 0 ? NSColor.systemYellowColor : NSColor.grayColor)};
    [[NSString stringWithFormat:@"%d. %@", index + 1, name] drawAtPoint:NSMakePoint(box.origin.x+38,box.origin.y+37) withAttributes:title];
    [detail drawAtPoint:NSMakePoint(box.origin.x+12,box.origin.y+17) withAttributes:small];
    NSString *status = !unlocked ? @"СНАЧАЛА ОТКРОЙТЕ ПРЕДЫДУЩИЙ" : level == maxLevel ? @"МАКС" : @"1 очко";
    [[NSString stringWithFormat:@"%d / %d · %@", level, maxLevel, status] drawAtPoint:NSMakePoint(box.origin.x+12,box.origin.y+2) withAttributes:badge];
}

@interface GameView () {
    Game game;
    BOOL mainMenu;
    BOOL preparingSkills;
    int workshopTab;
    NSInteger bestScore;
    BOOL bluePaint;
    NSTimer *timer;
    GameAudio *audio;
    unsigned heardShots, heardHits, heardCrashes;
    ChaseRoad road;
    NSImage *vehicleImage;
    int vehicleConfiguration;
    NSImage *menuBackground;
    NSImage *zombieFast;
    NSImage *zombieArmored;
    NSImage *zombieBoss;
    AnimatedMesh bossModel, fastRun, fastHit;
    NSImage *fastBody, *bossBody;
    NSImage *laserSprite;
    NSImage *carSprite;
    NSImage *muzzleFlash;
    NSImage *zombieSprite;
    NSImage *zombieStep;
    NSImage *zombieHit;
    NSImage *bulletSprite;
    CFTimeInterval lastTime;
}
@end
@implementation GameView
- (BOOL)acceptsFirstResponder { return YES; }
- (instancetype)initWithFrame:(NSRect)frame {
    if ((self = [super initWithFrame:frame])) {
        // Ресурсы загружаются один раз; путь не зависит от текущей директории.
        self.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
        road.load(loadSprite(@"road.png"));
        vehicleConfiguration = -1;
        menuBackground = loadSprite(@"menu_background.png");
        zombieFast = loadSprite(@"zombie_fast.png");
        zombieArmored = loadSprite(@"zombie_armored.png");
        zombieBoss = loadSprite(@"zombie_boss.png");
        fastRun.load(assetURL(@"fast_zombie/run.mesh").fileSystemRepresentation);
        fastHit.load(assetURL(@"fast_zombie/hit.mesh").fileSystemRepresentation);
        if (!bossModel.load(assetURL(@"boss_3d/boss.mesh").fileSystemRepresentation))
            NSLog(@"Не удалось загрузить 3D-модель босса");
        fastBody = makeBodyImage(fastHit);
        bossBody = makeBodyImage(bossModel);
        laserSprite = loadSprite(@"laser_beam.png");
        carSprite = loadSprite(@"car.png");
        muzzleFlash = loadSprite(@"muzzle_flash.png");
        zombieSprite = loadSprite(@"zombie.png");
        zombieStep = loadSprite(@"zombie_step.png");
        zombieHit = loadSprite(@"zombie_hit.png");
        bulletSprite = loadSprite(@"bullet.png");
        audio = [GameAudio new];
        mainMenu = YES;
        NSArray *saved = [[NSUserDefaults standardUserDefaults] arrayForKey:skillsKey];
        if (saved.count == 10) {
            for (int i=0; i<10 && game.machineSkillUnlocked(i); ++i) {
                if (![saved[i] isKindOfClass:NSNumber.class]) break;
                int level = std::clamp([saved[i] intValue], 0, Game::machineSkillMax(i));
                game.machineSkills[i] = level;
                game.skillPoints -= level;
            }
        }
        bestScore = [[NSUserDefaults standardUserDefaults] integerForKey:@"ZombieHighwayBestScore"];
        bluePaint = bestScore >= 15 && [[NSUserDefaults standardUserDefaults] boolForKey:@"ZombieHighwayBluePaint"];
        lastTime = CACurrentMediaTime();
        timer = [NSTimer scheduledTimerWithTimeInterval:1.0/60 target:self selector:@selector(tick:) userInfo:nil repeats:YES];
    }
    return self;
}
- (void)tick:(NSTimer *)sender {
    CFTimeInterval now = CACurrentMediaTime();
    bool active = !mainMenu && !game.upgradeMenu && game.carHP > 0;
    if (active) game.update((float)(now - lastTime));
    lastTime = now;
    if (game.score > bestScore) {
        bestScore = game.score;
        [[NSUserDefaults standardUserDefaults] setInteger:bestScore forKey:@"ZombieHighwayBestScore"];
    }
    bool twinVolley = heardShots < game.shotsFired && game.weapon == Weapon::Double;
    while (heardShots < game.shotsFired) { [audio playShot:(int)game.weapon]; ++heardShots; }
    if (twinVolley && heardHits < game.hits) {
        [audio playHitAtVolume:.19f];
        heardHits = game.hits;
    }
    while (heardHits < game.hits) { [audio playHitAtVolume:.5f]; ++heardHits; }
    while (heardCrashes < game.crashes) { [audio playCrash]; ++heardCrashes; }
    // Статичное меню и пауза не требуют перерисовки 60 раз в секунду.
    if (active) [self setNeedsDisplay:YES];
}
// Навыки настраиваются до начала забега; запуск не сбрасывает выбранные уровни.
- (void)startRun {
    mainMenu = NO; preparingSkills = NO; game.upgradeMenu = false;
    game.skillsLocked = true; game.left = game.right = game.firing = false;
    [self setNeedsDisplay:YES];
}
- (void)saveSkills {
    NSMutableArray *levels = [NSMutableArray arrayWithCapacity:10];
    for (int level : game.machineSkills) [levels addObject:@(level)];
    [[NSUserDefaults standardUserDefaults] setObject:levels forKey:skillsKey];
}
- (void)openSkills {
    mainMenu = NO; preparingSkills = YES; game.upgradeMenu = true; workshopTab = 3;
    [self setNeedsDisplay:YES];
}
- (void)backToMainMenu {
    preparingSkills = NO; mainMenu = YES; game.upgradeMenu = false;
    [self setNeedsDisplay:YES];
}
- (void)keyDown:(NSEvent *)event {
    if (event.keyCode == 46 && !event.isARepeat) { [audio toggleMute]; return; }
    if (mainMenu) {
        if (event.keyCode == 36 || event.keyCode == 49) [self startRun];
        return;
    }
    if (preparingSkills) {
        if ((event.keyCode == 48 || event.keyCode == 53) && !event.isARepeat) [self backToMainMenu];
        return;
    }
    if (event.keyCode == 48 && !event.isARepeat) { workshopTab = 0; game.toggleUpgradeMenu(); [self setNeedsDisplay:YES]; return; }
    if (game.upgradeMenu) return;
    if (event.keyCode == 123 || event.keyCode == 0) game.left = true;
    if (event.keyCode == 124 || event.keyCode == 2) game.right = true;
    if (event.keyCode == 49) { game.firing = true; game.shoot(); }
    if (event.keyCode == 15 && game.carHP <= 0) { game.reset(); mainMenu = YES; [self setNeedsDisplay:YES]; }
}
- (void)mouseDown:(NSEvent *)event {
    NSPoint point = [self convertPoint:event.locationInWindow fromView:nil];
    NSRect viewport = gameViewport(self.bounds);
    if (!NSPointInRect(point,viewport)) return;
    CGFloat scale = NSWidth(viewport)/NSWidth(gameBounds);
    point = NSMakePoint((point.x-NSMinX(viewport))/scale,(point.y-NSMinY(viewport))/scale);
    if (mainMenu) {
        if (NSPointInRect(point, NSMakeRect(270, 280, 260, 52))) [self startRun];
        else if (NSPointInRect(point, NSMakeRect(270, 210, 260, 52))) [self openSkills];
        else if (NSPointInRect(point, NSMakeRect(270, 155, 260, 42))) [audio toggleMute];
        else if (NSPointInRect(point, NSMakeRect(270, 110, 260, 36)) && bestScore >= 15) {
            bluePaint = !bluePaint;
            [[NSUserDefaults standardUserDefaults] setBool:bluePaint forKey:@"ZombieHighwayBluePaint"];
        }
        return;
    }
    if (preparingSkills) {
        if (NSPointInRect(point, NSMakeRect(410, 40, 270, 42))) { [self backToMainMenu]; return; }
        if (NSPointInRect(point,resetSkillsRect())) {
            for (int &level : game.machineSkills) level = 0;
            game.skillPoints = Game::initialSkillPoints;
            [self saveSkills];
            [self setNeedsDisplay:YES];
            return;
        }
        for (int i=0; i<10; ++i) if (NSPointInRect(point, skillRect(i))) {
            if (game.upgradeMachineSkill(i)) [self saveSkills];
            [self setNeedsDisplay:YES];
            return;
        }
        return;
    }
    if (!game.upgradeMenu) return;
    for (int tab = 0; tab < 3; ++tab) {
        if (NSPointInRect(point, NSMakeRect(85 + tab*130, 459, 120, 25))) { workshopTab = tab; [self setNeedsDisplay:YES]; return; }
    }
    for (int i = 0; i < 6; ++i) if (NSPointInRect(point, cardRect(i))) {
        if (workshopTab == 0) {
            switch (i) { case 0: game.upgradeDamage(); break; case 1: game.upgradeSpeed(); break;
                case 2: game.upgradeFireRate(); break; case 3: game.repair(); break; case 4: game.upgradeArmor(); break; }
        } else if (workshopTab == 1) game.selectWeapon(static_cast<Weapon>(i));
        else if (i < 4) game.selectAmmo(static_cast<Ammo>(i));
        [self setNeedsDisplay:YES]; return;
    }
}
- (void)keyUp:(NSEvent *)event {
    if (event.keyCode == 123 || event.keyCode == 0) game.left = false;
    if (event.keyCode == 124 || event.keyCode == 2) game.right = false;
    if (event.keyCode == 49) game.firing = false;
}
- (void)viewDidMoveToWindow {
    [super viewDidMoveToWindow];
    if (!self.window) { game.left = false; game.right = false; game.firing = false; }
}
- (void)drawRect:(NSRect)dirtyRect {
    CGContextRef c = NSGraphicsContext.currentContext.CGContext;
    CGContextSaveGState(c);
    NSRect viewport = gameViewport(self.bounds);
    [[NSColor colorWithCalibratedWhite:.025 alpha:1] setFill];
    NSRectFill(self.bounds);
    if (NSIsEmptyRect(viewport)) {
        CGContextRestoreGState(c);
        return;
    }
    CGContextClipToRect(c,viewport);
    CGContextTranslateCTM(c,NSMinX(viewport),NSMinY(viewport));
    CGFloat scale = NSWidth(viewport)/NSWidth(gameBounds);
    CGContextScaleCTM(c,scale,scale);
    CGContextSaveGState(c);
    if (game.shakeTime > 0 && !mainMenu && !game.upgradeMenu) CGContextTranslateCTM(c, 3 * std::sin(game.animationTime*85), 2 * std::cos(game.animationTime*63));
    ChaseCamera camera{game.carX};
    rect(c,0,0,800,600,.42,.41,.36);
    static NSColor *fogColor = [NSColor colorWithCalibratedRed:.61 green:.65 blue:.65 alpha:1];
    static NSColor *horizonColor = [NSColor colorWithCalibratedRed:.65 green:.69 blue:.69 alpha:1];
    static NSGradient *sky = [[NSGradient alloc] initWithStartingColor:horizonColor
        endingColor:[NSColor colorWithCalibratedRed:.37 green:.46 blue:.51 alpha:1]];
    [sky drawInRect:NSMakeRect(0,ChaseCamera::horizon-2,800,600-ChaseCamera::horizon+2) angle:90];
    road.draw(c,camera,game.distance);
    for (const auto &stain : game.bloodStains)
        drawBloodStain(c,camera,stain,game.distance,game.animationTime);
    for (const auto &body : game.fallenZombies) {
        float depth = body.roadY - game.distance;
        if (depth >= RoadDepth::fogOpaque) continue;
        ProjectObject projected(c,camera,body.x,depth);
        const float scale = body.type == ZombieType::Boss ? 4.5f :
                            body.type == ZombieType::Fast ? .85f :
                            body.type == ZombieType::Armored ? 1.25f : 1.f;
        NSImage *upright = body.type == ZombieType::Fast ? zombieFast :
                           body.type == ZombieType::Boss ? zombieBoss :
                           body.type == ZombieType::Armored ? zombieArmored : zombieSprite;
        NSImage *prone = body.type == ZombieType::Fast ? fastBody :
                         body.type == ZombieType::Boss ? bossBody : nil;
        float progress = std::clamp((game.animationTime-body.fallenAt)/.26f,0.f,1.f);
        float fall = progress*progress;
        CGContextSaveGState(c);
        CGContextTranslateCTM(c,body.x,depth-10*scale*fall);
        CGContextScaleCTM(c,scale,scale);
        CGContextSetRGBFillColor(c,.035,.025,.02,.28f*fall);
        CGContextFillEllipseInRect(c,CGRectMake(-17,-9,34,19));
        CGContextRotateCTM(c,body.side*.93f*fall);
        if (prone && fall > 0) {
            [prone drawInRect:NSMakeRect(-29,-28,58,58) fromRect:NSZeroRect
                     operation:NSCompositingOperationSourceOver fraction:fall*.89f];
        }
        if (!prone || fall < 1) {
            float height = 58 - 30*fall;
            [upright drawInRect:NSMakeRect(-23,-height/2,46,height) fromRect:NSZeroRect
                       operation:NSCompositingOperationSourceOver fraction:prone ? 1-fall : 1-.17f*fall];
        }
        CGContextRestoreGState(c);
    }
    for (const auto &casing : game.casings)
        drawCasing(c,casing,camera,game.distance,game.animationTime,false);
    // Препятствия и предметы отличаются формой и цветом.
    for (const auto &o : game.obstacles) {
        ProjectObject projected(c,camera,o.x,o.y);
        rect(c, o.x-27, o.y-19, 54, 38, .22, .18, .15);
        rect(c, o.x-24, o.y-5, 48, 10, .85, .53, .12);
        rect(c, o.x-17, o.y-19, 5, 38, .72, .70, .62);
        rect(c, o.x+12, o.y-19, 5, 38, .72, .70, .62);
    }
    for (const auto &item : game.pickups) {
        ProjectObject projected(c,camera,item.x,item.y);
        if (item.type == PickupType::Repair) rect(c, item.x-15, item.y-15, 30, 30, .18, .65, .3);
        else if (item.type == PickupType::RapidFire) rect(c, item.x-15, item.y-15, 30, 30, .15, .48, .8);
        else rect(c, item.x-15, item.y-15, 30, 30, .85, .65, .12);
        rect(c, item.x-3, item.y-10, 6, 20, .95, .95, .9);
        rect(c, item.x-10, item.y-3, 20, 6, .95, .95, .9);
    }
    std::vector<const Zombie *> visible;
    for (const auto &z : game.zombies)
        if (z.y < RoadDepth::fogOpaque) visible.push_back(&z);
    std::stable_sort(visible.begin(),visible.end(),[](auto a, auto b){ return a->y > b->y; });
    for (const Zombie *enemy : visible) {
        const auto &z = *enemy;
        ProjectObject projected(c,camera,z.x,z.y);
        CGFloat scale = z.type == ZombieType::Boss ? 4.5 : (z.type == ZombieType::Armored ? 1.25 : (z.type == ZombieType::Fast ? .85 : 1));
        CGContextSaveGState(c);
        CGContextTranslateCTM(c, z.x, z.y);
        CGContextScaleCTM(c, scale, scale);
        // При попадании временно показываем позу реакции, затем возвращаем цикл ходьбы.
        bool secondStep = std::sin(game.animationTime * 8 + z.x * .05) > 0;
        NSImage *variant = z.type == ZombieType::Fast ? zombieFast : z.type == ZombieType::Armored ? zombieArmored : z.type == ZombieType::Boss ? zombieBoss : nil;
        NSImage *pose = variant ? variant : (z.hitTime > 0 && zombieHit ? zombieHit : (secondStep && zombieStep ? zombieStep : zombieSprite));
        const unsigned char *modelPixels = nullptr;
        int meshResolution = AnimatedMesh::size;
        if (z.type == ZombieType::Fast) {
            meshResolution = 96;
            float heading = std::atan2(z.velocityX,z.speed);
            if (z.hitTime > .125f) modelPixels = fastHit.render(0,heading,meshResolution);
            if (!modelPixels) {
                double phase = z.runCycle + (z.id % 17) / 17.;
                modelPixels = fastRun.render(phase*2,heading,meshResolution);
            }
        }
        if (z.type == ZombieType::Boss) {
            float heading = std::clamp((game.carX - z.x) / 270.f, -.55f, .55f);
            modelPixels = bossModel.render(game.animationTime, heading);
        }
        if (modelPixels) {
            CGImageRef image = createMeshImage(modelPixels, meshResolution);
            CGContextDrawImage(c, CGRectMake(-29,-27,58,58), image);
            CGImageRelease(image);
        } else if (pose) [pose drawInRect:NSMakeRect(-23, -27, 46, 58) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1];
        else circle(c, 0, 0, 13, .5, .7, .3);
        CGContextRestoreGState(c);
        if (z.burnTime > 0)
            drawBurningZombie(c,z.x,z.y,scale,game.animationTime+z.id*.137,
                              std::min(1.f,z.burnTime*2.2f));
        if (z.slowTime > 0) {
            CGContextSetRGBStrokeColor(c, .25, .8, 1, .9); CGContextSetLineWidth(c, 2);
            CGContextStrokeEllipseInRect(c, CGRectMake(z.x-23*scale,z.y-28*scale,46*scale,56*scale));
        }
        CGFloat barY = z.y + 32 * scale + 7;
        rect(c, z.x-15*scale, barY, 30*scale, 4, .25, .10, .10);
        rect(c, z.x-15*scale, barY, 30.f * scale * z.hp / z.maxHP, 4, .35, .85, .28);
        if (z.type == ZombieType::Fast) circle(c, z.x, barY+9, 4, .2, .7, 1);
        else if (z.type == ZombieType::Armored) circle(c, z.x, barY+9, 4, .8, .8, .8);
        else if (z.type == ZombieType::Boss) circle(c, z.x, barY+9, 6, 1, .18, .1);
    }
    for (const auto &bullet : game.bullets) {
        if (bullet.weapon == Weapon::Flamethrower) {
            // След каждой порции перекрывает интервал до следующей, поэтому струя выглядит цельной.
            for (int i=5; i>=0; --i) {
                float depth = bullet.y - i*FlameShot::speed*.04f;
                if (depth < RoadDepth::projectileStart) continue;
                float age = (depth-RoadDepth::projectileStart)/FlameShot::speed;
                ProjectObject projected(c,camera,bullet.x,depth);
                CGContextTranslateCTM(c,0,30*std::clamp((285.f-depth)/130.f,0.f,1.f));
                drawFlamePuff(c,bullet.x,depth,age,game.animationTime-i*.047);
            }
            continue;
        }
        ProjectObject projected(c,camera,bullet.x,bullet.y);
        CGContextTranslateCTM(c,0,30*std::clamp((285.f-bullet.y)/130.f,0.f,1.f));
        CGFloat pulse = 1.0 + .12 * std::sin(game.animationTime * 28);
        if (bullet.weapon == Weapon::Laser) rect(c, bullet.x-2, bullet.y-15, 4, 30, .25, .9, 1);
        else if (bullet.weapon == Weapon::Rocket) rect(c, bullet.x-5, bullet.y-14, 10, 28, .8, .3, .13);
        else if (bulletSprite) [bulletSprite drawInRect:NSMakeRect(bullet.x-7*pulse, bullet.y-13, 14*pulse, 26) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1];
        else rect(c, bullet.x-3, bullet.y-7, 6, 14, 1, .85, .25);
    }
    if (game.laserBeamTime > 0 && laserSprite) {
        // Один нарисованный спрайт пульсирует и растягивается до края экрана.
        CGFloat width = 95 + 15 * std::sin(game.animationTime * 30);
        CGFloat opacity = std::min(1.f, game.laserBeamTime * 12.f);
        float nearX=camera.x(game.laserBeamX,100), nearY=camera.screenY(100)+90;
        float farX=camera.x(game.laserBeamX,RoadDepth::shotLimit), farY=camera.screenY(RoadDepth::shotLimit);
        CGContextSaveGState(c);
        CGContextTranslateCTM(c,nearX,nearY);
        CGContextRotateCTM(c,-std::atan2(farX-nearX,farY-nearY));
        [laserSprite drawInRect:NSMakeRect(-width/2,0,width,std::hypot(farX-nearX,farY-nearY))
                      fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:opacity];
        CGContextRestoreGState(c);
    }
    for (const auto &hit : game.impacts) {
        ProjectObject projected(c,camera,hit.x,hit.y);
        drawBloodImpact(c,hit);
    }
    int configuration = int(game.weapon) + (bluePaint ? 6 : 0);
    if (configuration != vehicleConfiguration) {
        NSArray *names = @[@"machine_gun",@"twin",@"scatter",@"flame",@"rocket",@"laser"];
        NSString *module = [NSString stringWithFormat:@"vehicle/%@.mesh", names[int(game.weapon)]];
        NSArray *socket = [NSDictionary dictionaryWithContentsOfURL:assetURL(@"vehicle/mount.plist")][@"offset"];
        AnimatedMesh body, attachment;
        if (body.load(assetURL(bluePaint ? @"vehicle/car_blue.mesh" : @"vehicle/car.mesh").fileSystemRepresentation)) {
            if (socket.count == 3 && attachment.load(assetURL(module).fileSystemRepresentation))
                body.attachStatic(attachment,{[socket[0] floatValue],[socket[1] floatValue],[socket[2] floatValue]});
        }
        // Фиксированный вид сзади позволяет сгладить силуэт один раз при смене комплектации.
        constexpr int side = 1536;
        vehicleImage = nil;
        if (const auto *pixels = body.render(0, 0, side)) {
            CGImageRef image = createMeshImage(pixels, side);
            vehicleImage = [[NSImage alloc] initWithCGImage:image size:NSMakeSize(290,290)];
            CGImageRelease(image);
        }
        vehicleConfiguration = configuration;
    }
    float x = camera.x(game.carX,100);
    float y = camera.screenY(100) - (game.recoilTime > 0 ? 2 : 0);
    CGContextSetRGBFillColor(c,0,0,0,.28);
    CGContextFillEllipseInRect(c,CGRectMake(x-64,y-64,128,75));
    if (vehicleImage) {
        CGContextSetInterpolationQuality(c,kCGInterpolationHigh);
        [vehicleImage drawInRect:NSMakeRect(x-145,y-145,290,290) fromRect:NSZeroRect
                       operation:NSCompositingOperationSourceOver fraction:1 respectFlipped:YES
                           hints:@{NSImageHintInterpolation:@(NSImageInterpolationHigh)}];
    }
    else [carSprite drawInRect:NSMakeRect(x-38,y-48,76,96)];
    for (const auto &casing : game.casings)
        drawCasing(c,casing,camera,game.distance,game.animationTime,true);
    for (const auto &trace : game.tracers)
        drawTracer(c,trace,camera,game.recoilTime > 0 ? 2 : 0);
    if (game.weapon == Weapon::Flamethrower && game.flashTime > 0)
        drawFlameJet(c,x,y+89,game.animationTime,std::min(1.f,game.flashTime*12.f));
    if (muzzleFlash && game.flashTime > 0 && game.weapon != Weapon::Double && game.weapon != Weapon::Flamethrower) {
        // Три последовательные фазы одной нарисованной вспышки: рост, пик и затухание.
        CGFloat width, height, opacity;
        if (game.flashTime > 0.08f) { width = 25; height = 31; opacity = 0.85; }
        else if (game.flashTime > 0.04f) { width = 35; height = 43; opacity = 1.0; }
        else { width = 23; height = 32; opacity = 0.55; }
        [muzzleFlash drawInRect:NSMakeRect(x-width/2, y+91, width, height)
                      fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:opacity];
    }
    // Один слой дымки закрывает сразу дорогу, силуэты, попадания и трассы.
    const float fogBottom = camera.screenY(RoadDepth::fogStart);
    const float fogHeight = ChaseCamera::horizon - fogBottom;
    const CGFloat opacityStop = (camera.screenY(RoadDepth::fogOpaque) - fogBottom) / fogHeight;
    static NSGradient *fog = [[NSGradient alloc] initWithColorsAndLocations:
        [fogColor colorWithAlphaComponent:0], 0.,
        [fogColor colorWithAlphaComponent:.15], .22 * opacityStop,
        [fogColor colorWithAlphaComponent:.56], .52 * opacityStop,
        [fogColor colorWithAlphaComponent:.90], .80 * opacityStop,
        fogColor, opacityStop, horizonColor, 1., nil];
    [fog drawInRect:NSMakeRect(0,fogBottom,800,fogHeight) angle:90];

    if (game.carDamageFlash > 0) {
        CGContextSetRGBFillColor(c, 1, .05, .02, game.carDamageFlash * .65);
        CGContextFillRect(c, CGRectMake(0, 0, 800, 600));
    }
    CGContextRestoreGState(c);
    NSDictionary *damageStyle = @{NSFontAttributeName:[NSFont boldSystemFontOfSize:12], NSForegroundColorAttributeName:NSColor.whiteColor};
    NSDictionary *critStyle = @{NSFontAttributeName:[NSFont boldSystemFontOfSize:21], NSForegroundColorAttributeName:[NSColor colorWithCalibratedRed:1 green:.72 blue:.2 alpha:1]};
    for (const auto &d : game.damageTexts) {
        float visibility = std::clamp((RoadDepth::fogOpaque - d.y) /
            (RoadDepth::fogOpaque - RoadDepth::fogStart), 0.f, 1.f);
        if (visibility <= 0) continue;
        CGContextSaveGState(c);
        CGContextSetAlpha(c,visibility);
        NSString *label = d.critical ? [NSString stringWithFormat:@"КРИТ -%d", d.amount] : [NSString stringWithFormat:@"-%d", d.amount];
        [label drawAtPoint:NSMakePoint(camera.x(d.x,d.y)+12, camera.screenY(d.y)+28+(1-d.time/.8)*28) withAttributes:d.critical ? critStyle : damageStyle];
        CGContextRestoreGState(c);
    }
    NSDictionary *style = @{NSFontAttributeName: [NSFont boldSystemFontOfSize:20], NSForegroundColorAttributeName: NSColor.whiteColor};
    [[NSString stringWithFormat:@"Зомби: %d", game.score] drawAtPoint:NSMakePoint(20, gameBounds.size.height-42) withAttributes:style];
    NSDictionary *hint = @{NSFontAttributeName: [NSFont systemFontOfSize:13], NSForegroundColorAttributeName: NSColor.whiteColor};
    [[NSString stringWithFormat:@"Прочность: %d / %d", game.carHP, game.maxCarHP()] drawAtPoint:NSMakePoint(20, gameBounds.size.height-70) withAttributes:hint];
    [[NSColor colorWithCalibratedWhite:.12 alpha:.9] setFill]; NSRectFill(NSMakeRect(20, 511, 150, 8));
    [[NSColor colorWithCalibratedRed:.85 green:.21 blue:.16 alpha:1] setFill]; NSRectFill(NSMakeRect(20, 511, 150.f * game.carHP / game.maxCarHP(), 8));
    NSArray *weaponNames = @[@"Пулемёт", @"Двойная пушка", @"Дробовик", @"Огнемёт", @"Ракетница", @"Лазер"];
    [[NSString stringWithFormat:@"Оружие: %@", weaponNames[(int)game.weapon]] drawAtPoint:NSMakePoint(585, 535) withAttributes:hint];
    if (game.weapon == Weapon::Laser) {
        [[NSColor colorWithCalibratedWhite:.12 alpha:.9] setFill]; NSRectFill(NSMakeRect(585, 520, 140, 7));
        [[NSColor colorWithCalibratedRed:.2 green:.75 blue:1 alpha:1] setFill]; NSRectFill(NSMakeRect(585, 520, 140.f * (game.laserLock > 0 ? game.laserLock / 2.f : game.laserHeat), 7));
    }
    const Zombie *boss = nullptr;
    for (const auto &z : game.zombies) if (z.type == ZombieType::Boss) { boss = &z; break; }
    if (boss && !mainMenu && !game.upgradeMenu) {
        [[NSColor colorWithCalibratedWhite:.08 alpha:.9] setFill]; NSRectFill(NSMakeRect(250, 574, 300, 12));
        [[NSColor colorWithCalibratedRed:.9 green:.18 blue:.12 alpha:1] setFill]; NSRectFill(NSMakeRect(250, 574, 300.f * std::max(0,boss->hp) / boss->maxHP, 12));
        [[NSString stringWithFormat:@"БОСС · ФАЗА %d / 3", 4-boss->bossPhase] drawAtPoint:NSMakePoint(337, 555) withAttributes:hint];
    }
    if (game.bossWarning > 0 && !mainMenu && !game.upgradeMenu) {
        NSDictionary *warning = @{NSFontAttributeName:[NSFont boldSystemFontOfSize:23], NSForegroundColorAttributeName:NSColor.systemRedColor};
        [boss ? @"БОСС В АТАКЕ!" : @"ВНИМАНИЕ: БОСС!" drawAtPoint:NSMakePoint(310, 475) withAttributes:warning];
    }
    if (game.bossWinNotice > 0 && !mainMenu && !game.upgradeMenu) [@"БОСС ПОБЕЖДЁН · +10 МОНЕТ" drawAtPoint:NSMakePoint(295, 450) withAttributes:style];
    if (game.waveNotice > 0 && !mainMenu && !game.upgradeMenu) {
        NSDictionary *waveStyle = @{NSFontAttributeName:[NSFont boldSystemFontOfSize:27], NSForegroundColorAttributeName:NSColor.whiteColor};
        [[NSString stringWithFormat:@"ВОЛНА %d", game.wave] drawAtPoint:NSMakePoint(330, 520) withAttributes:waveStyle];
        if (game.wave > 1) [[NSString stringWithFormat:@"Прошлая волна: %d зомби · +3 монеты", game.lastWaveKills] drawAtPoint:NSMakePoint(285, 495) withAttributes:hint];
    }
    if (game.laserLock > 0 && game.weapon == Weapon::Laser) [@"ЛАЗЕР ОСТЫВАЕТ" drawAtPoint:NSMakePoint(610, 565) withAttributes:hint];
    [[NSString stringWithFormat:@"Волна: %d", game.wave] drawAtPoint:NSMakePoint(20, gameBounds.size.height-110) withAttributes:hint];
    if (game.rapidFireTime > 0) [[NSString stringWithFormat:@"Быстрый огонь: %.0f с", game.rapidFireTime] drawAtPoint:NSMakePoint(20, gameBounds.size.height-130) withAttributes:hint];
    [[NSString stringWithFormat:@"Монеты: %d", game.coins] drawAtPoint:NSMakePoint(20, gameBounds.size.height-90) withAttributes:hint];
    [@"← → / A D — движение   Пробел — огонь   Tab — улучшения   M — звук" drawAtPoint:NSMakePoint(20, 20) withAttributes:hint];
    if (game.upgradeMenu) {
        [[NSColor colorWithCalibratedWhite:0 alpha:.72] setFill]; NSRectFill(gameBounds);
        NSBezierPath *panel = [NSBezierPath bezierPathWithRoundedRect:NSMakeRect(65, 25, 670, 510) xRadius:18 yRadius:18];
        [[NSColor colorWithCalibratedRed:.075 green:.09 blue:.1 alpha:.98] setFill]; [panel fill];
        NSDictionary *heading = @{NSFontAttributeName:[NSFont boldSystemFontOfSize:27], NSForegroundColorAttributeName:NSColor.whiteColor};
        NSDictionary *sub = @{NSFontAttributeName:[NSFont systemFontOfSize:13], NSForegroundColorAttributeName:[NSColor colorWithCalibratedWhite:.75 alpha:1]};
        [preparingSkills ? @"НАВЫКИ ПУЛЕМЁТА" : @"МАСТЕРСКАЯ" drawAtPoint:NSMakePoint(85, 490) withAttributes:heading];
        if (!preparingSkills) [[NSString stringWithFormat:@"МОНЕТЫ: %d", game.coins] drawAtPoint:NSMakePoint(570, 498) withAttributes:heading];
        NSArray<NSString *> *tabs = @[@"УЛУЧШЕНИЯ", @"ОРУЖИЕ", @"БОЕПРИПАСЫ", @"ПУЛЕМЁТ"];
        for (int i = 0; i < (preparingSkills ? 0 : 3); ++i) {
            NSRect tab = NSMakeRect(85+i*130, 459, 120, 25);
            [[NSColor colorWithCalibratedWhite:i==workshopTab ? .32 : .17 alpha:1] setFill];
            [[NSBezierPath bezierPathWithRoundedRect:tab xRadius:5 yRadius:5] fill];
            [tabs[i] drawAtPoint:NSMakePoint(tab.origin.x+7, tab.origin.y+5) withAttributes:sub];
        }
        NSString *(^price)(int, BOOL) = ^NSString *(int value, BOOL maxed) { return maxed ? @"УЛУЧШЕНО ДО МАКСИМУМА" : [NSString stringWithFormat:@"ЦЕНА: %d монет", value]; };
        if (workshopTab == 0) {
            drawCard(0, @"scope", @"Урон", [NSString stringWithFormat:@"Уровень %d / 5 · %d урона", game.damageLevel, game.weapon == Weapon::Double ? game.twinDamage() : game.weapon == Weapon::Flamethrower ? game.flameDamage() : game.bulletDamage()], price(game.damageCost(), game.damageLevel==Game::maxLevel), game.coins>=game.damageCost() && game.damageLevel<Game::maxLevel);
            drawCard(1, @"arrow.up.forward", @"Скорость пули", (game.weapon == Weapon::Double ? @"Для оружия с летящими снарядами" : [NSString stringWithFormat:@"Уровень %d / 5 · %.0f ед./с", game.speedLevel, game.bulletSpeed()]), price(game.speedCost(), game.speedLevel==Game::maxLevel), game.coins>=game.speedCost() && game.speedLevel<Game::maxLevel);
            drawCard(2, @"bolt.fill", @"Скорострельность", [NSString stringWithFormat:@"Уровень %d / 5", game.fireRateLevel], price(game.fireRateCost(), game.fireRateLevel==Game::maxLevel), game.coins>=game.fireRateCost() && game.fireRateLevel<Game::maxLevel);
            drawCard(3, @"wrench.and.screwdriver.fill", @"Ремонт", [NSString stringWithFormat:@"+1 прочность · %d / %d", game.carHP, game.maxCarHP()], game.carHP==game.maxCarHP() ? @"МАШИНА ИСПРАВНА" : price(Game::repairCost, NO), game.carHP<game.maxCarHP() && game.coins>=Game::repairCost);
            drawCard(4, @"shield.fill", @"Защита", [NSString stringWithFormat:@"Уровень %d / 5 · +2 прочности", game.armorLevel], price(game.armorCost(), game.armorLevel==Game::maxLevel), game.coins>=game.armorCost() && game.armorLevel<Game::maxLevel);
        } else if (workshopTab == 1) {
            NSArray *names = @[@"Пулемёт", @"Двойная пушка", @"Дробовик", @"Огнемёт", @"Ракетница", @"Лазер"];
            NSArray *details = @[@"Одна пуля", @"Две мгновенные трассы · редкий залп", @"Пять снарядов веером, близко", @"Огонь до тумана · поджог на 3,2 с", @"Медленный взрыв по площади", @"Уничтожает с попадания · перегрев"];
            NSArray *icons = @[@"scope", @"bolt.horizontal.circle.fill", @"sparkles", @"flame.fill", @"burst.fill", @"arrow.up"];
            for (int i=0; i<6; ++i) {
                NSString *status = game.weapon == (Weapon)i ? @"ВЫБРАНО" : @"УСТАНОВИТЬ";
                drawCard(i, icons[i], names[i], details[i], status, YES);
            }
        } else if (workshopTab == 2) {
            NSArray *names = @[@"Обычные", @"Бронебойные I", @"Зажигательные", @"Замедляющие"];
            NSArray *details = @[@"Без дополнительного эффекта", @"Поражают двух зомби", @"Поджигают на 2 секунды", @"Замедляют на 2 секунды"];
            NSArray *icons = @[@"circle.fill", @"arrow.up.to.line", @"flame.fill", @"snowflake"];
            for (int i=0; i<4; ++i) {
                NSString *status = game.ammo == (Ammo)i ? @"ВЫБРАНО" : game.ownedAmmo[i] ? @"ВЫБРАТЬ" : price(Game::ammoCost((Ammo)i), NO);
                drawCard(i, icons[i], names[i], details[i], status, game.ownedAmmo[i] || game.coins>=Game::ammoCost((Ammo)i));
            }
        } else {
            NSArray *names = @[@"Критический шанс", @"Сила крита", @"Рикошет", @"Тяжёлые пули", @"Темп огня", @"Начальная скорость", @"Пробитие", @"Поджог", @"Замедление", @"Охотник за наградой"];
            NSArray *desc = @[@"+10% шанса критического удара", @"+1× к множителю критического урона", @"После попадания ищет следующую цель впереди", @"+1 урона пулемёта за уровень", @"+20% к скорострельности за уровень", @"+25% скорости пуль за уровень", @"Пуля проходит через одного зомби", @"Поджигает на 2–4 секунды", @"Замедляет на 2–4 секунды", @"+1 монета за убийство за уровень"];
            NSArray *icons = @[@"scope", @"burst.fill", @"arrow.triangle.turn.up.right.diamond.fill", @"arrow.up.circle.fill", @"bolt.fill", @"hare.fill", @"arrow.up.to.line", @"flame.fill", @"snowflake", @"dollarsign.circle.fill"];
            for (int i=0; i<10; ++i) drawSkill(i, icons[i], names[i], desc[i], game.machineSkills[i], Game::machineSkillMax(i), game.skillPoints, game.machineSkillUnlocked(i));
            [[NSString stringWithFormat:@"ОЧКИ: %d · НАВЫКИ ОТКРЫВАЮТСЯ ПО ПОРЯДКУ", game.skillPoints] drawAtPoint:NSMakePoint(85, 90) withAttributes:sub];
        }
        if (preparingSkills) {
            [[NSColor colorWithCalibratedRed:.32 green:.16 blue:.13 alpha:1] setFill];
            [[NSBezierPath bezierPathWithRoundedRect:resetSkillsRect() xRadius:8 yRadius:8] fill];
            [@"СБРОСИТЬ НАВЫКИ" drawAtPoint:NSMakePoint(107,51) withAttributes:sub];
            [[NSColor colorWithCalibratedRed:.18 green:.23 blue:.25 alpha:1] setFill];
            [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(410, 40, 270, 42) xRadius:8 yRadius:8] fill];
            [@"НАЗАД В ГЛАВНОЕ МЕНЮ" drawAtPoint:NSMakePoint(430, 54) withAttributes:sub];
        } else [@"TAB — ВЕРНУТЬСЯ В ИГРУ" drawAtPoint:NSMakePoint(420, 55) withAttributes:sub];
    }
    if (mainMenu) {
        // Иллюстрация под меню; затемняем её слегка, а не скрываем целиком.
        if (menuBackground) [menuBackground drawInRect:gameBounds fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1];
        [[NSColor colorWithCalibratedRed:.025 green:.035 blue:.04 alpha:menuBackground ? .18 : .86] setFill]; NSRectFillUsingOperation(gameBounds, NSCompositingOperationSourceOver);
        NSBezierPath *panel = [NSBezierPath bezierPathWithRoundedRect:NSMakeRect(200, 105, 400, 400) xRadius:22 yRadius:22];
        [[NSColor colorWithCalibratedRed:.08 green:.10 blue:.11 alpha:.96] setFill]; [panel fill];
        [[NSColor colorWithCalibratedRed:.9 green:.32 blue:.12 alpha:1] setFill]; NSRectFill(NSMakeRect(230, 466, 340, 3));
        NSDictionary *title = @{NSFontAttributeName:[NSFont boldSystemFontOfSize:32], NSForegroundColorAttributeName:NSColor.whiteColor};
        NSDictionary *subtitle = @{NSFontAttributeName:[NSFont systemFontOfSize:13], NSForegroundColorAttributeName:[NSColor colorWithCalibratedWhite:.7 alpha:1]};
        NSDictionary *button = @{NSFontAttributeName:[NSFont boldSystemFontOfSize:18], NSForegroundColorAttributeName:NSColor.whiteColor};
        [@"ZOMBIE HIGHWAY" drawAtPoint:NSMakePoint(253, 420) withAttributes:title];
        [@"ВЫЖИВАЙ. УЛУЧШАЙ. УНИЧТОЖАЙ." drawAtPoint:NSMakePoint(267, 393) withAttributes:subtitle];
        NSArray *labels = @[@"НАЧАТЬ ИГРУ", @"НАВЫКИ ПУЛЕМЁТА", @"ВКЛЮЧИТЬ / ВЫКЛЮЧИТЬ ЗВУК", bestScore >= 15 ? (bluePaint ? @"ОБЛИК: ГОЛУБОЙ" : @"ОБЛИК: СТАНДАРТНЫЙ") : @"ОБЛИК: ОТКРОЕТСЯ НА 15 УБИЙСТВАХ"];
        NSRect boxes[] = {NSMakeRect(270,280,260,52), NSMakeRect(270,210,260,52), NSMakeRect(270,155,260,42), NSMakeRect(270,110,260,36)};
        for (int i=0;i<4;++i) {
            [[NSColor colorWithCalibratedRed:i==0 ? .77 : .16 green:i==0 ? .23 : .19 blue:i==0 ? .10 : .20 alpha:1] setFill];
            [[NSBezierPath bezierPathWithRoundedRect:boxes[i] xRadius:10 yRadius:10] fill];
            NSDictionary *attrs = i>=2 ? subtitle : button;
            NSSize textSize = [labels[i] sizeWithAttributes:attrs];
            [labels[i] drawAtPoint:NSMakePoint(NSMidX(boxes[i])-textSize.width/2, NSMidY(boxes[i])-textSize.height/2) withAttributes:attrs];
        }
        [[NSString stringWithFormat:@"РЕКОРД: %ld    ·    ОЧКИ НАВЫКОВ: %d", (long)bestScore, game.skillPoints] drawAtPoint:NSMakePoint(246, 78) withAttributes:subtitle];
        [@"ENTER — старт    ·    M — звук" drawAtPoint:NSMakePoint(290, 52) withAttributes:subtitle];
    }
    if (!mainMenu && game.carHP <= 0) {
        [[NSColor colorWithCalibratedWhite:0 alpha:.85] setFill]; NSRectFill(gameBounds);
        NSDictionary *large = @{NSFontAttributeName:[NSFont boldSystemFontOfSize:31], NSForegroundColorAttributeName:NSColor.whiteColor};
        NSDictionary *line = @{NSFontAttributeName:[NSFont systemFontOfSize:19], NSForegroundColorAttributeName:NSColor.whiteColor};
        [@"ЗАБЕГ ЗАВЕРШЁН" drawAtPoint:NSMakePoint(240, 390) withAttributes:large];
        [[NSString stringWithFormat:@"Волна: %d    Уничтожено: %d", game.wave, game.score] drawAtPoint:NSMakePoint(245, 345) withAttributes:line];
        [[NSString stringWithFormat:@"Заработано монет: %d    Боссов: %u", game.earnedCoins, game.bossWins] drawAtPoint:NSMakePoint(245, 310) withAttributes:line];
        [[NSString stringWithFormat:@"Рекорд: %ld", (long)bestScore] drawAtPoint:NSMakePoint(245, 275) withAttributes:line];
        [@"R — вернуться в главное меню" drawAtPoint:NSMakePoint(245, 225) withAttributes:line];
    }
    CGContextRestoreGState(c);
}
@end

