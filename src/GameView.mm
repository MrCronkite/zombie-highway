#import "GameView.h"
#import "SpriteLoader.h"
#import "Audio.h"
#include "Game.hpp"
#include "RoadTiling.hpp"

static void rect(CGContextRef c, CGFloat x, CGFloat y, CGFloat w, CGFloat h, CGFloat r, CGFloat g, CGFloat b) {
    CGContextSetRGBFillColor(c, r, g, b, 1);
    CGContextFillRect(c, CGRectMake(x, y, w, h));
}
static void circle(CGContextRef c, CGFloat x, CGFloat y, CGFloat radius, CGFloat r, CGFloat g, CGFloat b) {
    CGContextSetRGBFillColor(c, r, g, b, 1);
    CGContextFillEllipseInRect(c, CGRectMake(x-radius, y-radius, radius*2, radius*2));
}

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
    NSImage *roadSprite;
    NSImage *menuBackground;
    NSImage *zombieFast;
    NSImage *zombieArmored;
    NSImage *zombieBoss;
    NSImage *bossFrames[4];
    NSImage *laserSprite;
    NSImage *carSprite;
    NSImage *muzzleFlash;
    NSImage *zombieSprite;
    NSImage *zombieStep;
    NSImage *zombieHit;
    NSImage *bulletSprite;
    NSImage *impactSprite;
    NSImage *flameFrames[3];
    CFTimeInterval lastTime;
}
@end
@implementation GameView
- (BOOL)acceptsFirstResponder { return YES; }
- (instancetype)initWithFrame:(NSRect)frame {
    if ((self = [super initWithFrame:frame])) {
        // Ресурсы загружаются один раз; путь не зависит от текущей директории.
        [self setBoundsSize:NSMakeSize(800, 600)]; // Логические координаты независимо от размера окна.
        roadSprite = loadSprite(@"road.png");
        menuBackground = loadSprite(@"menu_background.png");
        zombieFast = loadSprite(@"zombie_fast.png");
        zombieArmored = loadSprite(@"zombie_armored.png");
        zombieBoss = loadSprite(@"zombie_boss.png");
        bossFrames[0] = zombieBoss;
        bossFrames[1] = loadSprite(@"zombie_boss_02.png");
        bossFrames[2] = loadSprite(@"zombie_boss_03.png");
        bossFrames[3] = loadSprite(@"zombie_boss_04.png");
        laserSprite = loadSprite(@"laser_beam.png");
        carSprite = loadSprite(@"car.png");
        muzzleFlash = loadSprite(@"muzzle_flash.png");
        zombieSprite = loadSprite(@"zombie.png");
        zombieStep = loadSprite(@"zombie_step.png");
        zombieHit = loadSprite(@"zombie_hit.png");
        bulletSprite = loadSprite(@"bullet.png");
        impactSprite = loadSprite(@"impact.png");
        flameFrames[0] = loadSprite(@"flame_01.png");
        flameFrames[1] = loadSprite(@"flame_02.png");
        flameFrames[2] = loadSprite(@"flame_03.png");
        audio = [GameAudio new];
        mainMenu = YES;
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
    while (heardShots < game.shotsFired) { [audio playShot:(int)game.weapon]; ++heardShots; }
    while (heardHits < game.hits) { [audio playHit]; ++heardHits; }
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
        for (int i=0; i<10; ++i) if (NSPointInRect(point, skillRect(i))) { game.upgradeMachineSkill(i); [self setNeedsDisplay:YES]; return; }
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
    CGContextScaleCTM(c, self.bounds.size.width / 800.0, self.bounds.size.height / 600.0);
    if (game.shakeTime > 0 && !mainMenu && !game.upgradeMenu) CGContextTranslateCTM(c, 3 * std::sin(game.animationTime*85), 2 * std::cos(game.animationTime*63));
    if (roadSprite) {
        // Отражаем каждый второй участок: одинаковые края примыкают друг к другу.
        // Это убирает ступеньку обочины и жёлтой разметки между разными PNG.
        const CGFloat tileHeight = 1200;
        CGFloat offset = std::fmod(game.distance, tileHeight);
        int section = (int)(game.distance / tileHeight);
        for (int tile = 0; tile < 2; ++tile) {
            CGFloat y = tile * tileHeight - offset;
            CGContextSaveGState(c);
            if (roadTileFlipped(section + tile)) {
                CGContextTranslateCTM(c, 0, 2 * y + tileHeight);
                CGContextScaleCTM(c, 1, -1);
            }
            [roadSprite drawInRect:NSMakeRect(0, y, 800, tileHeight)
                          fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1];
            CGContextRestoreGState(c);
        }
    } else {
        // Играть можно и без файла с картой.
        rect(c, 0, 0, 800, 600, .20, .33, .18);
        rect(c, 180, 0, 440, 600, .18, .19, .20);
    }
    // Декорации за пределами проезжей части не мешают управлению.
    for (int i=-1; i<4; ++i) {
        CGFloat y = i*250 - std::fmod(game.distance, 250.f);
        rect(c, 42, y+50, 38, 68, .20, .18, .17);
        rect(c, 48, y+72, 26, 16, .27, .32, .30);
        rect(c, 715, y+120, 43, 56, .22, .19, .16);
        rect(c, 722, y+140, 28, 13, .28, .30, .27);
        circle(c, 115, y+190, 6, .35, .29, .19);
        circle(c, 680, y+40, 9, .35, .29, .19);
    }
    // Препятствия и предметы отличаются формой и цветом.
    for (const auto &o : game.obstacles) {
        rect(c, o.x-27, o.y-19, 54, 38, .22, .18, .15);
        rect(c, o.x-24, o.y-5, 48, 10, .85, .53, .12);
        rect(c, o.x-17, o.y-19, 5, 38, .72, .70, .62);
        rect(c, o.x+12, o.y-19, 5, 38, .72, .70, .62);
    }
    for (const auto &item : game.pickups) {
        if (item.type == PickupType::Repair) rect(c, item.x-15, item.y-15, 30, 30, .18, .65, .3);
        else if (item.type == PickupType::RapidFire) rect(c, item.x-15, item.y-15, 30, 30, .15, .48, .8);
        else rect(c, item.x-15, item.y-15, 30, 30, .85, .65, .12);
        rect(c, item.x-3, item.y-10, 6, 20, .95, .95, .9);
        rect(c, item.x-10, item.y-3, 20, 6, .95, .95, .9);
    }
    for (const auto &z : game.zombies) {
        // Небольшое покачивание создаёт ощущение шага; разные позиции не синхронизированы.
        CGFloat scale = z.type == ZombieType::Boss ? 1.8 : (z.type == ZombieType::Armored ? 1.25 : (z.type == ZombieType::Fast ? .85 : 1));
        CGFloat sway = std::sin(game.animationTime * 9 + z.x * .05) * 0.08;
        CGContextSaveGState(c);
        CGContextTranslateCTM(c, z.x, z.y);
        CGContextRotateCTM(c, sway);
        CGContextScaleCTM(c, scale, scale);
        // При попадании временно показываем позу реакции, затем возвращаем цикл ходьбы.
        bool secondStep = std::sin(game.animationTime * 8 + z.x * .05) > 0;
        // У босса отдельный цикл ходьбы; при отсутствии кадра используем исходный.
        int bossFrame = ((int)(game.animationTime * 6)) % 4;
        NSImage *bossPose = bossFrames[bossFrame] ? bossFrames[bossFrame] : zombieBoss;
        NSImage *variant = z.type == ZombieType::Fast ? zombieFast : z.type == ZombieType::Armored ? zombieArmored : z.type == ZombieType::Boss ? bossPose : nil;
        NSImage *pose = variant ? variant : (z.hitTime > 0 && zombieHit ? zombieHit : (secondStep && zombieStep ? zombieStep : zombieSprite));
        if (pose) [pose drawInRect:NSMakeRect(-23, -27, 46, 58) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1];
        else circle(c, 0, 0, 13, .5, .7, .3);
        CGContextRestoreGState(c);
        if (z.burnTime > 0 && flameFrames[0]) {
            int frame = ((int)(game.animationTime * 12)) % 3;
            [flameFrames[frame] drawInRect:NSMakeRect(z.x-18*scale, z.y-20*scale, 36*scale, 52*scale) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:.7];
        }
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
        CGFloat pulse = 1.0 + .12 * std::sin(game.animationTime * 28);
        if (bullet.weapon == Weapon::Laser) rect(c, bullet.x-2, bullet.y-15, 4, 30, .25, .9, 1);
        else if (bullet.weapon == Weapon::Flamethrower) {
            // Каждый сгусток огня проигрывает собственный цикл из трёх изображений.
            float age = std::max(0.f, .6f - bullet.life);
            int frame = (int)(age * 12.f) % 3;
            CGFloat size = 32 + 16 * std::min(age / .6f, 1.f);
            CGFloat alpha = std::min(1.f, std::max(0.f, bullet.life / .16f));
            if (flameFrames[frame]) [flameFrames[frame] drawInRect:NSMakeRect(bullet.x-size/2, bullet.y-size*.65, size, size*1.5) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:alpha];
            else circle(c, bullet.x, bullet.y, 9*pulse, 1, .45, .08);
        }
        else if (bullet.weapon == Weapon::Rocket) rect(c, bullet.x-5, bullet.y-14, 10, 28, .8, .3, .13);
        else if (bulletSprite) [bulletSprite drawInRect:NSMakeRect(bullet.x-7*pulse, bullet.y-13, 14*pulse, 26) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1];
        else rect(c, bullet.x-3, bullet.y-7, 6, 14, 1, .85, .25);
    }
    if (game.laserBeamTime > 0 && laserSprite) {
        // Один нарисованный спрайт пульсирует и растягивается до края экрана.
        CGFloat width = 95 + 15 * std::sin(game.animationTime * 30);
        CGFloat opacity = std::min(1.f, game.laserBeamTime * 12.f);
        [laserSprite drawInRect:NSMakeRect(game.laserBeamX-width/2, 132, width, 468)
                      fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:opacity];
    }
    for (const auto &hit : game.impacts) {
        // Эффект живёт независимо от зомби, в том числе после смертельного попадания.
        CGFloat progress = 1.0 - hit.time / .32;
        CGFloat size = 74 + progress * 60;
        if (impactSprite) [impactSprite drawInRect:NSMakeRect(hit.x-size/2, hit.y-size/2, size, size) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1.0-progress];
    }
    float x = game.carX;
    CGFloat recoil = game.recoilTime > 0 ? 3 : 0;
    if (carSprite) {
        [carSprite drawInRect:NSMakeRect(x-38, 61-recoil, 76, 96)
                     fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1.0];
    } else {
        // Запасной рисунок, если файл спрайта отсутствует.
        rect(c, x-30, 65, 60, 80, .68, .10, .09);
        rect(c, x-3, 136, 6, 20, .45, .47, .48);
    }
    if (bluePaint) {
        CGContextSetRGBFillColor(c, .18, .72, .9, .8);
        CGContextFillRect(c, CGRectMake(x-18, 68-recoil, 5, 65));
        CGContextFillRect(c, CGRectMake(x+13, 68-recoil, 5, 65));
    }
    if (muzzleFlash && game.flashTime > 0) {
        // Три последовательные фазы одной нарисованной вспышки: рост, пик и затухание.
        CGFloat width, height, opacity;
        if (game.flashTime > 0.08f) { width = 25; height = 31; opacity = 0.85; }
        else if (game.flashTime > 0.04f) { width = 35; height = 43; opacity = 1.0; }
        else { width = 23; height = 32; opacity = 0.55; }
        [muzzleFlash drawInRect:NSMakeRect(x-width/2, 118, width, height)
                      fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:opacity];
    }
    if (game.carDamageFlash > 0) {
        CGContextSetRGBFillColor(c, 1, .05, .02, game.carDamageFlash * .65);
        CGContextFillRect(c, CGRectMake(0, 0, 800, 600));
    }
    CGContextRestoreGState(c);
    NSDictionary *damageStyle = @{NSFontAttributeName:[NSFont boldSystemFontOfSize:12], NSForegroundColorAttributeName:NSColor.whiteColor};
    NSDictionary *critStyle = @{NSFontAttributeName:[NSFont boldSystemFontOfSize:21], NSForegroundColorAttributeName:[NSColor colorWithCalibratedRed:1 green:.72 blue:.2 alpha:1]};
    for (const auto &d : game.damageTexts) {
        NSString *label = d.critical ? [NSString stringWithFormat:@"КРИТ -%d", d.amount] : [NSString stringWithFormat:@"-%d", d.amount];
        [label drawAtPoint:NSMakePoint(d.x+12, d.y+28+(1-d.time/.8)*28) withAttributes:d.critical ? critStyle : damageStyle];
    }
    NSDictionary *style = @{NSFontAttributeName: [NSFont boldSystemFontOfSize:20], NSForegroundColorAttributeName: NSColor.whiteColor};
    [[NSString stringWithFormat:@"Зомби: %d", game.score] drawAtPoint:NSMakePoint(20, self.bounds.size.height-42) withAttributes:style];
    NSDictionary *hint = @{NSFontAttributeName: [NSFont systemFontOfSize:13], NSForegroundColorAttributeName: NSColor.whiteColor};
    [[NSString stringWithFormat:@"Прочность: %d / %d", game.carHP, game.maxCarHP()] drawAtPoint:NSMakePoint(20, self.bounds.size.height-70) withAttributes:hint];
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
    [[NSString stringWithFormat:@"Волна: %d", game.wave] drawAtPoint:NSMakePoint(20, self.bounds.size.height-110) withAttributes:hint];
    if (game.rapidFireTime > 0) [[NSString stringWithFormat:@"Быстрый огонь: %.0f с", game.rapidFireTime] drawAtPoint:NSMakePoint(20, self.bounds.size.height-130) withAttributes:hint];
    [[NSString stringWithFormat:@"Монеты: %d", game.coins] drawAtPoint:NSMakePoint(20, self.bounds.size.height-90) withAttributes:hint];
    [@"← → / A D — движение   Пробел — огонь   Tab — улучшения   M — звук" drawAtPoint:NSMakePoint(20, 20) withAttributes:hint];
    if (game.upgradeMenu) {
        [[NSColor colorWithCalibratedWhite:0 alpha:.72] setFill]; NSRectFill(self.bounds);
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
            drawCard(0, @"scope", @"Урон", [NSString stringWithFormat:@"Уровень %d / 5 · %d урона", game.damageLevel, game.bulletDamage()], price(game.damageCost(), game.damageLevel==Game::maxLevel), game.coins>=game.damageCost() && game.damageLevel<Game::maxLevel);
            drawCard(1, @"arrow.up.forward", @"Скорость пули", [NSString stringWithFormat:@"Уровень %d / 5 · %.0f ед./с", game.speedLevel, game.bulletSpeed()], price(game.speedCost(), game.speedLevel==Game::maxLevel), game.coins>=game.speedCost() && game.speedLevel<Game::maxLevel);
            drawCard(2, @"bolt.fill", @"Скорострельность", [NSString stringWithFormat:@"Уровень %d / 5", game.fireRateLevel], price(game.fireRateCost(), game.fireRateLevel==Game::maxLevel), game.coins>=game.fireRateCost() && game.fireRateLevel<Game::maxLevel);
            drawCard(3, @"wrench.and.screwdriver.fill", @"Ремонт", [NSString stringWithFormat:@"+1 прочность · %d / %d", game.carHP, game.maxCarHP()], game.carHP==game.maxCarHP() ? @"МАШИНА ИСПРАВНА" : price(Game::repairCost, NO), game.carHP<game.maxCarHP() && game.coins>=Game::repairCost);
            drawCard(4, @"shield.fill", @"Защита", [NSString stringWithFormat:@"Уровень %d / 5 · +2 прочности", game.armorLevel], price(game.armorCost(), game.armorLevel==Game::maxLevel), game.coins>=game.armorCost() && game.armorLevel<Game::maxLevel);
        } else if (workshopTab == 1) {
            NSArray *names = @[@"Пулемёт", @"Двойная пушка", @"Дробовик", @"Огнемёт", @"Ракетница", @"Лазер"];
            NSArray *details = @[@"Одна пуля", @"Две пули", @"Пять снарядов веером, близко", @"Поджигает на близкой дистанции", @"Медленный взрыв по площади", @"Уничтожает с попадания · перегрев"];
            NSArray *icons = @[@"scope", @"bolt.horizontal.circle.fill", @"sparkles", @"flame.fill", @"burst.fill", @"arrow.up"];
            for (int i=0; i<6; ++i) {
                NSString *status = game.weapon == (Weapon)i ? @"ВЫБРАНО" : game.ownedWeapons[i] ? @"ВЫБРАТЬ" : price(Game::weaponCost((Weapon)i), NO);
                drawCard(i, icons[i], names[i], details[i], status, game.ownedWeapons[i] || game.coins>=Game::weaponCost((Weapon)i));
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
            [[NSString stringWithFormat:@"ОЧКИ: %d · НАВЫКИ ОТКРЫВАЮТСЯ ПО ПОРЯДКУ", game.skillPoints] drawAtPoint:NSMakePoint(85, 70) withAttributes:sub];
        }
        if (preparingSkills) {
            [[NSColor colorWithCalibratedRed:.18 green:.23 blue:.25 alpha:1] setFill];
            [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(410, 40, 270, 42) xRadius:8 yRadius:8] fill];
            [@"НАЗАД В ГЛАВНОЕ МЕНЮ" drawAtPoint:NSMakePoint(430, 54) withAttributes:sub];
        } else [@"TAB — ВЕРНУТЬСЯ В ИГРУ" drawAtPoint:NSMakePoint(420, 55) withAttributes:sub];
    }
    if (mainMenu) {
        // Иллюстрация под меню; затемняем её слегка, а не скрываем целиком.
        if (menuBackground) [menuBackground drawInRect:self.bounds fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1];
        [[NSColor colorWithCalibratedRed:.025 green:.035 blue:.04 alpha:menuBackground ? .18 : .86] setFill]; NSRectFillUsingOperation(self.bounds, NSCompositingOperationSourceOver);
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
        [[NSColor colorWithCalibratedWhite:0 alpha:.85] setFill]; NSRectFill(self.bounds);
        NSDictionary *large = @{NSFontAttributeName:[NSFont boldSystemFontOfSize:31], NSForegroundColorAttributeName:NSColor.whiteColor};
        NSDictionary *line = @{NSFontAttributeName:[NSFont systemFontOfSize:19], NSForegroundColorAttributeName:NSColor.whiteColor};
        [@"ЗАБЕГ ЗАВЕРШЁН" drawAtPoint:NSMakePoint(240, 390) withAttributes:large];
        [[NSString stringWithFormat:@"Волна: %d    Уничтожено: %d", game.wave, game.score] drawAtPoint:NSMakePoint(245, 345) withAttributes:line];
        [[NSString stringWithFormat:@"Заработано монет: %d    Боссов: %u", game.earnedCoins, game.bossWins] drawAtPoint:NSMakePoint(245, 310) withAttributes:line];
        [[NSString stringWithFormat:@"Рекорд: %ld", (long)bestScore] drawAtPoint:NSMakePoint(245, 275) withAttributes:line];
        [@"R — вернуться в главное меню" drawAtPoint:NSMakePoint(245, 225) withAttributes:line];
    }
}
@end

