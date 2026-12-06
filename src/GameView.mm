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
#import "SkillTreeView.h"
#import "MenuView.h"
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
    const float y = camera.screenY(100) + (trace.pellet ? 88 : 104) - recoil;
    const float endX = camera.x(trace.carX + trace.laneOffset + trace.slope*(trace.endY-RoadDepth::projectileStart),trace.endY);
    const float endY = std::max(y + 8, camera.screenY(trace.endY) + 12 * camera.scale(trace.endY));
    const float age = Tracer::duration - trace.time;
    const float flight = (trace.pellet ? .043f : .065f) + .035f * std::clamp((trace.endY-155.f)/1000.f,0.f,1.f);
    const float position = std::clamp(age / flight,0.f,1.f);
    const float after = std::clamp((age-flight)/(Tracer::duration-flight),0.f,1.f);
    const float dx = endX-x, dy = endY-y;
    const float distance = std::hypot(dx,dy);
    const float head = distance * position;
    const float tail = std::min(head, (trace.pellet ? 17.f : 29.f+27.f*(1-position))*(1-after));

    CGContextSaveGState(c);
    CGContextSetBlendMode(c,kCGBlendModePlusLighter);
    CGContextSaveGState(c);
    CGContextTranslateCTM(c,x,y);
    CGContextRotateCTM(c,std::atan2(dy,dx));
    if (tail > .75f) {
        const float thickness = (trace.pellet ? .65f : 1.45f-.50f*position)*(1-.8f*after);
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
        float size = (trace.pellet ? .51f : 1.f)*(1.f-.35f*position);
        CGContextSetRGBFillColor(c,1,.38,.07,.45);
        CGContextFillEllipseInRect(c,CGRectMake(-5*size,-2*size,9*size,4*size));
        CGContextSetRGBFillColor(c,1,.94,.72,.92);
        CGContextFillEllipseInRect(c,CGRectMake(-3*size,-.88f*size,5*size,1.76f*size));
        CGContextRestoreGState(c);
    }

    const float flash = trace.pellet ? 0.f : std::max(0.f, 2*life-1);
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

static NSString *const skillsKey = @"ZombieHighwayMachineSkills";

@interface GameView () {
    Game game;
    BOOL mainMenu;
    BOOL confirmingLeave;
    BOOL preparingSkills;
    int selectedSkill;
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
        carSprite = loadSprite(@"car.png");
        muzzleFlash = loadSprite(@"muzzle_flash.png");
        zombieSprite = loadSprite(@"zombie.png");
        zombieStep = loadSprite(@"zombie_step.png");
        zombieHit = loadSprite(@"zombie_hit.png");
        bulletSprite = loadSprite(@"bullet.png");
        audio = [GameAudio new];
        mainMenu = YES;
        NSArray *saved = [[NSUserDefaults standardUserDefaults] arrayForKey:skillsKey];
        if (saved.count == Game::machineSkillCount) {
            for (int i=0; i<Game::machineSkillCount; ++i) {
                if (!game.machineSkillUnlocked(i) || ![saved[i] isKindOfClass:NSNumber.class]) continue;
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
    mainMenu = NO; preparingSkills = NO; confirmingLeave = NO; game.upgradeMenu = false;
    game.skillsLocked = true; game.left = game.right = game.firing = false;
    [audio setMenuMusic:NO];
    [self setNeedsDisplay:YES];
}
- (void)saveSkills {
    NSMutableArray *levels = [NSMutableArray arrayWithCapacity:Game::machineSkillCount];
    for (int level : game.machineSkills) [levels addObject:@(level)];
    [[NSUserDefaults standardUserDefaults] setObject:levels forKey:skillsKey];
}
- (void)openSkills {
    mainMenu = NO; preparingSkills = YES; game.upgradeMenu = true; selectedSkill = 0;
    [self setNeedsDisplay:YES];
}
- (void)backToMainMenu {
    preparingSkills = NO; confirmingLeave = NO; mainMenu = YES; game.upgradeMenu = false;
    [audio setMenuMusic:YES];
    [self setNeedsDisplay:YES];
}
- (void)finishRun {
    game.reset();
    [self backToMainMenu];
}
- (void)toggleWorkshop {
    if (!game.upgradeMenu) workshopTab = 0;
    game.toggleUpgradeMenu();
    [self setNeedsDisplay:YES];
}
- (void)keyDown:(NSEvent *)event {
    if (event.keyCode == 46 && !event.isARepeat) { [audio toggleMute]; [self setNeedsDisplay:YES]; return; }
    if (mainMenu) {
        if (event.keyCode == 36 || event.keyCode == 49) [self startRun];
        return;
    }
    if (preparingSkills) {
        if ((event.keyCode == 48 || event.keyCode == 53) && !event.isARepeat) [self backToMainMenu];
        return;
    }
    if (game.carHP <= 0) {
        if (event.keyCode == 15 || event.keyCode == 53) [self finishRun];
        return;
    }
    if (confirmingLeave) {
        if (event.keyCode == 53 || event.keyCode == 48) { confirmingLeave = NO; [self setNeedsDisplay:YES]; }
        return;
    }
    if ((event.keyCode == 48 || event.keyCode == 53) && !event.isARepeat) {
        [self toggleWorkshop];
        return;
    }
    if (game.upgradeMenu) return;
    if (event.keyCode == 123 || event.keyCode == 0) game.left = true;
    if (event.keyCode == 124 || event.keyCode == 2) game.right = true;
    if (event.keyCode == 49) { game.firing = true; game.shoot(); }
}
- (void)mouseDown:(NSEvent *)event {
    NSPoint point = [self convertPoint:event.locationInWindow fromView:nil];
    NSRect viewport = gameViewport(self.bounds);
    if (!NSPointInRect(point,viewport)) return;
    CGFloat scale = NSWidth(viewport)/NSWidth(gameBounds);
    point = NSMakePoint((point.x-NSMinX(viewport))/scale,(point.y-NSMinY(viewport))/scale);
    if (mainMenu) {
        switch (mainActionAt(point)) {
            case MainAction::Start: [self startRun]; break;
            case MainAction::Skills: [self openSkills]; break;
            case MainAction::Sound: [audio toggleMute]; break;
            case MainAction::Paint:
                if (bestScore >= 15) {
                    bluePaint = !bluePaint;
                    [[NSUserDefaults standardUserDefaults] setBool:bluePaint forKey:@"ZombieHighwayBluePaint"];
                }
                break;
            case MainAction::Quit: [NSApp terminate:self]; break;
            case MainAction::None: return;
        }
        [self setNeedsDisplay:YES];
        return;
    }
    if (preparingSkills) {
        if (NSPointInRect(point, skillBackRect())) { [self backToMainMenu]; return; }
        if (NSPointInRect(point,skillResetRect())) {
            for (int &level : game.machineSkills) level = 0;
            game.skillPoints = Game::initialSkillPoints;
            [self saveSkills];
            [self setNeedsDisplay:YES];
            return;
        }
        if (NSPointInRect(point,skillPurchaseRect())) {
            if (game.upgradeMachineSkill(selectedSkill)) [self saveSkills];
        } else {
            int node = skillNodeAtPoint(point);
            if (node >= 0) selectedSkill = node;
        }
        [self setNeedsDisplay:YES];
        return;
    }
    if (game.carHP <= 0) {
        if (NSPointInRect(point,resultsMenuRect())) [self finishRun];
        return;
    }
    if (!game.upgradeMenu) return;
    if (confirmingLeave) {
        if (NSPointInRect(point,leaveConfirmRect())) [self finishRun];
        else if (NSPointInRect(point,leaveCancelRect())) { confirmingLeave = NO; [self setNeedsDisplay:YES]; }
        return;
    }
    if (NSPointInRect(point,workshopResumeRect())) { [self toggleWorkshop]; return; }
    if (NSPointInRect(point,workshopExitRect())) {
        confirmingLeave = YES;
        [self setNeedsDisplay:YES];
        return;
    }
    for (int tab = 0; tab < workshopTabCount; ++tab) {
        if (NSPointInRect(point, workshopTabRect(tab))) { workshopTab = tab; [self setNeedsDisplay:YES]; return; }
    }
    for (int i = 0; i < 6; ++i) if (NSPointInRect(point, workshopCardRect(i))) {
        if (workshopTab == 0) {
            switch (i) { case 0: game.upgradeDamage(); break; case 1: game.upgradeSpeed(); break;
                case 2: game.upgradeFireRate(); break; case 3: game.repair(); break; case 4: game.upgradeArmor(); break; }
        } else if (workshopTab == 1 && i < weaponCount) game.selectWeapon(static_cast<Weapon>(i));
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
    if (mainMenu) {
        drawMainMenu(menuBackground,bestScore,game.skillPoints,audio.muted,bluePaint);
        CGContextRestoreGState(c);
        return;
    }
    if (preparingSkills) {
        drawSkillTree(game,selectedSkill);
        CGContextRestoreGState(c);
        return;
    }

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
        ProjectObject projected(c,camera,bullet.x,bullet.y);
        CGContextTranslateCTM(c,0,30*std::clamp((285.f-bullet.y)/130.f,0.f,1.f));
        CGFloat pulse = 1.0 + .12 * std::sin(game.animationTime * 28);
        if (bulletSprite) [bulletSprite drawInRect:NSMakeRect(bullet.x-7*pulse, bullet.y-13, 14*pulse, 26) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1];
        else rect(c, bullet.x-3, bullet.y-7, 6, 14, 1, .85, .25);
    }
    for (const auto &hit : game.impacts) {
        ProjectObject projected(c,camera,hit.x,hit.y);
        drawBloodImpact(c,hit);
    }
    int configuration = int(game.weapon) + (bluePaint ? weaponCount : 0);
    if (configuration != vehicleConfiguration) {
        NSArray *names = @[@"machine_gun",@"twin",@"scatter"];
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
    if (muzzleFlash && game.flashTime > 0 && game.weapon != Weapon::Double) {
        // Три последовательные фазы одной нарисованной вспышки: рост, пик и затухание.
        CGFloat width, height, opacity;
        if (game.flashTime > 0.08f) { width = 25; height = 31; opacity = 0.85; }
        else if (game.flashTime > 0.04f) { width = 35; height = 43; opacity = 1.0; }
        else { width = 23; height = 32; opacity = 0.55; }
        if (game.weapon == Weapon::Shotgun) { width *= 1.55; height *= 1.24; }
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
    NSArray *weaponNames = @[@"Пулемёт", @"Двойная пушка", @"Дробовик"];
    [[NSString stringWithFormat:@"Оружие: %@", weaponNames[(int)game.weapon]] drawAtPoint:NSMakePoint(585, 535) withAttributes:hint];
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
    [[NSString stringWithFormat:@"Волна: %d", game.wave] drawAtPoint:NSMakePoint(20, gameBounds.size.height-110) withAttributes:hint];
    if (game.rapidFireTime > 0) [[NSString stringWithFormat:@"Быстрый огонь: %.0f с", game.rapidFireTime] drawAtPoint:NSMakePoint(20, gameBounds.size.height-130) withAttributes:hint];
    [[NSString stringWithFormat:@"Монеты: %d", game.coins] drawAtPoint:NSMakePoint(20, gameBounds.size.height-90) withAttributes:hint];
    [@"← → / A D — движение   Пробел — огонь   Tab / Esc — мастерская   M — звук" drawAtPoint:NSMakePoint(20, 20) withAttributes:hint];
    if (game.upgradeMenu) drawWorkshop(game,workshopTab,confirmingLeave);
    if (game.carHP <= 0) drawRunResults(game,bestScore);
    CGContextRestoreGState(c);
}
@end

