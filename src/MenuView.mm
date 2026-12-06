#import "MenuView.h"
#include "Game.hpp"

namespace {
constexpr NSRect canvas = {{0,0},{800,600}};
constexpr NSRect mainButtons[] = {{ {452,324},{304,52} },{{452,264},{304,46}},
                                  {{452,207},{147,40}},{{609,207},{147,40}},{{452,101},{304,38}}};

NSColor *rgb(CGFloat r, CGFloat g, CGFloat b) {
    return [NSColor colorWithCalibratedRed:r green:g blue:b alpha:1];
}
NSColor *ink() { return rgb(.91,.94,.93); }
NSColor *muted() { return rgb(.59,.69,.70); }
NSColor *teal() { return rgb(.38,.80,.79); }
NSColor *gold() { return rgb(1,.70,.34); }
NSColor *border() { return rgb(.20,.31,.33); }

void panel(NSRect rect, NSColor *fill, NSColor *stroke = nil, CGFloat radius = 8) {
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:rect xRadius:radius yRadius:radius];
    [fill setFill]; [path fill];
    if (stroke) { [stroke setStroke]; [path stroke]; }
}
void text(NSString *value, CGFloat x, CGFloat y, CGFloat size, NSColor *color,
          NSFontWeight weight = NSFontWeightRegular) {
    [value drawAtPoint:NSMakePoint(x,y) withAttributes:@{NSFontAttributeName:[NSFont systemFontOfSize:size weight:weight],
                                                       NSForegroundColorAttributeName:color}];
}
void icon(NSString *name, NSRect bounds, NSColor *color) {
    NSImage *symbol = [NSImage imageWithSystemSymbolName:name accessibilityDescription:nil];
    symbol = [symbol imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithPaletteColors:@[color]]];
    NSSize size = symbol.size;
    if (size.width <= 0 || size.height <= 0) return;
    CGFloat scale = MIN(bounds.size.width/size.width,bounds.size.height/size.height);
    [symbol drawInRect:NSMakeRect(NSMidX(bounds)-size.width*scale/2,NSMidY(bounds)-size.height*scale/2,
                                 size.width*scale,size.height*scale)];
}
void button(NSRect rect, NSString *value, NSString *symbol, bool primary = false, bool enabled = true) {
    NSColor *foreground = primary ? rgb(.12,.079,.047) : enabled ? ink() : muted();
    panel(rect,primary ? gold() : rgb(.09,.15,.17),primary ? nil : border());
    icon(symbol,NSMakeRect(NSMinX(rect)+12,NSMidY(rect)-8,16,16),primary ? foreground : muted());
    text(value,NSMinX(rect)+36,NSMidY(rect)-8,13,foreground,NSFontWeightSemibold);
}
void card(int index, NSString *symbol, NSString *name, NSString *detail, NSString *status,
          bool available, bool equipped = false) {
    NSRect rect = workshopCardRect(index);
    const CGFloat x = NSMinX(rect), y = NSMinY(rect);
    NSColor *accent = equipped ? teal() : available ? gold() : muted();
    panel(rect,equipped ? rgb(.092,.20,.21) : rgb(.085,.15,.17),equipped ? teal() : border());
    panel(NSMakeRect(x+12,y+36,36,36),rgb(.13,.22,.24),nil,7);
    icon(symbol,NSMakeRect(x+19,y+43,22,22),accent);
    text(name,x+58,y+51,15,ink(),NSFontWeightBold);
    text(detail,x+58,y+32,11,muted());
    text(status,x+58,y+12,11,accent,NSFontWeightSemibold);
}
NSString *price(int cost, bool limit) {
    return limit ? @"Макс. уровень" : [NSString stringWithFormat:@"%d мон.",cost];
}
}

MainAction mainActionAt(NSPoint point) {
    for (int i=0; i<5; ++i) if (NSPointInRect(point,mainButtons[i])) return static_cast<MainAction>(i);
    return MainAction::None;
}
NSRect workshopTabRect(int index) { return NSMakeRect(43,407-index*50,153,41); }
NSRect workshopCardRect(int index) { return NSMakeRect(221 + (index%2)*265,371 - (index/2)*92,253,81); }
NSRect workshopResumeRect() { return NSMakeRect(565,62,174,42); }
NSRect workshopExitRect() { return NSMakeRect(43,62,153,42); }
NSRect leaveCancelRect() { return NSMakeRect(237,226,154,40); }
NSRect leaveConfirmRect() { return NSMakeRect(405,226,159,40); }
NSRect resultsMenuRect() { return NSMakeRect(287,148,226,44); }

void drawMainMenu(NSImage *background, NSInteger bestScore, int points, bool mutedAudio, bool bluePaint) {
    [rgb(.04,.08,.09) setFill]; NSRectFill(canvas);
    [background drawInRect:canvas];
    static NSGradient *shade = [[NSGradient alloc] initWithStartingColor:[rgb(.025,.055,.064) colorWithAlphaComponent:0]
                                                           endingColor:[rgb(.025,.055,.064) colorWithAlphaComponent:.84]];
    [shade drawInRect:canvas angle:0];
    panel(NSMakeRect(431,77,346,460),[rgb(.037,.081,.099) colorWithAlphaComponent:.96],border(),15);
    [gold() setFill]; NSRectFill(NSMakeRect(452,508,47,3));
    text(@"ZOMBIE",452,450,47,ink(),NSFontWeightHeavy);
    text(@"HIGHWAY",452,399,48,gold(),NSFontWeightHeavy);
    button(mainButtons[0],@"Начать игру",@"play.fill",true);
    text(@"↵",727,341,16,rgb(.24,.16,.09),NSFontWeightBold);
    button(mainButtons[1],@"Навыки пулемёта",@"point.3.connected.trianglepath.dotted");
    text([NSString stringWithFormat:@"%d очк.",points],691,278,12,gold(),NSFontWeightSemibold);
    button(mainButtons[2],mutedAudio ? @"Без звука" : @"Звук включён",mutedAudio ? @"speaker.slash.fill" : @"speaker.wave.2.fill");
    button(mainButtons[3],bestScore >= 15 ? (bluePaint ? @"Голубой" : @"Красный") : @"Облик",bestScore >= 15 ? @"paintpalette.fill" : @"lock.fill",false,bestScore >= 15);
    if (bestScore < 15) text(@"Облик откроется при 15 убийствах",452,181,11,muted());
    text([NSString stringWithFormat:@"Рекорд  ·  %ld зомби",(long)bestScore],452,151,13,ink(),NSFontWeightMedium);
    button(mainButtons[4],@"Выйти из игры",@"rectangle.portrait.and.arrow.right");
}

void drawWorkshop(const Game &game, int tab, bool confirmExit) {
    [[rgb(.02,.05,.06) colorWithAlphaComponent:.68] setFill]; NSRectFill(canvas);
    panel(NSMakeRect(26,42,748,516),rgb(.045,.088,.107),border(),14);
    panel(NSMakeRect(38,118,163,355),rgb(.065,.124,.143),nil,10);
    text(@"Мастерская",43,503,33,ink(),NSFontWeightHeavy);
    text(@"ПАУЗА",46,479,10,teal(),NSFontWeightBold);
    panel(NSMakeRect(601,490,138,49),rgb(.12,.18,.18),border(),8);
    text(@"МОНЕТЫ",614,518,9,muted(),NSFontWeightBold);
    text([NSString stringWithFormat:@"%d",game.coins],614,494,19,gold(),NSFontWeightHeavy);
    NSArray *tabs = @[@"Улучшения",@"Оружие"];
    NSArray *tabIcons = @[@"slider.horizontal.3",@"scope"];
    for (int i=0; i<workshopTabCount; ++i) {
        NSRect bounds = workshopTabRect(i);
        if (tab == i) panel(bounds,rgb(.13,.25,.27),teal(),7);
        icon(tabIcons[i],NSMakeRect(54,NSMidY(bounds)-8,16,16),tab == i ? teal() : muted());
        text(tabs[i],78,NSMidY(bounds)-8,13,tab == i ? ink() : muted(),NSFontWeightSemibold);
    }
    text([NSString stringWithFormat:@"Волна %d",game.wave],53,219,16,ink(),NSFontWeightBold);
    text([NSString stringWithFormat:@"Прочность  %d / %d",game.carHP,game.maxCarHP()],53,194,12,muted());
    panel(NSMakeRect(53,181,129,5),border(),nil,2);
    panel(NSMakeRect(53,181,129.f*std::clamp(float(game.carHP)/game.maxCarHP(),0.f,1.f),5),teal(),nil,2);

    if (tab == 0) {
        const int damage = game.weapon == Weapon::Double ? game.twinDamage() :
                           game.weapon == Weapon::Shotgun ? game.pelletDamage() : game.bulletDamage();
        card(0,@"scope",@"Урон",[NSString stringWithFormat:@"Ур. %d / 5 · %d за попадание",game.damageLevel,damage],
             price(game.damageCost(),game.damageLevel==Game::maxLevel),game.coins>=game.damageCost() && game.damageLevel<Game::maxLevel);
        card(1,@"arrow.up.forward",@"Скорость пули",[NSString stringWithFormat:@"Ур. %d / 5 · для пулемёта",game.speedLevel],
             price(game.speedCost(),game.speedLevel==Game::maxLevel),game.coins>=game.speedCost() && game.speedLevel<Game::maxLevel);
        card(2,@"bolt.fill",@"Скорострельность",[NSString stringWithFormat:@"Уровень %d / 5",game.fireRateLevel],
             price(game.fireRateCost(),game.fireRateLevel==Game::maxLevel),game.coins>=game.fireRateCost() && game.fireRateLevel<Game::maxLevel);
        card(3,@"wrench.and.screwdriver.fill",@"Ремонт",@"+1 к текущей прочности",
             game.carHP>=game.maxCarHP() ? @"Машина исправна" : price(Game::repairCost,false),
             game.coins>=Game::repairCost && game.carHP<game.maxCarHP());
        card(4,@"shield.fill",@"Защита",[NSString stringWithFormat:@"Ур. %d / 5 · +2 к максимуму",game.armorLevel],
             price(game.armorCost(),game.armorLevel==Game::maxLevel),game.coins>=game.armorCost() && game.armorLevel<Game::maxLevel);
    } else if (tab == 1) {
        NSArray *names = @[@"Пулемёт",@"Двойная пушка",@"Дробовик"];
        NSArray *details = @[@"Навыки из главного меню",@"Две мгновенные трассы",@"15 дробин широким веером"];
        NSArray *icons = @[@"scope",@"bolt.horizontal.circle.fill",@"sparkles"];
        for (int i=0; i<weaponCount; ++i) {
            bool equipped = game.weapon == static_cast<Weapon>(i);
            card(i,icons[i],names[i],details[i],equipped ? @"Установлено" : @"Установить бесплатно",!equipped,equipped);
        }
    }
    button(workshopExitRect(),@"В главное меню",@"arrow.uturn.backward");
    button(workshopResumeRect(),@"Продолжить",@"play.fill",true);
    text(@"Tab",704,76,11,rgb(.32,.23,.14),NSFontWeightSemibold);

    if (!confirmExit) return;
    [[rgb(.016,.03,.036) colorWithAlphaComponent:.74] setFill]; NSRectFill(canvas);
    panel(NSMakeRect(214,198,372,179),rgb(.068,.13,.15),teal(),12);
    text(@"Завершить забег?",237,328,24,ink(),NSFontWeightBold);
    text(@"Прогресс текущего забега будет сброшен.",237,296,13,muted());
    button(leaveCancelRect(),@"Отмена",@"xmark");
    button(leaveConfirmRect(),@"В главное меню",@"arrow.uturn.backward",true);
}

void drawRunResults(const Game &game, NSInteger bestScore) {
    [[rgb(.025,.04,.05) colorWithAlphaComponent:.78] setFill]; NSRectFill(canvas);
    panel(NSMakeRect(241,114,318,344),rgb(.05,.106,.12),border(),14);
    text(@"Забег завершён",271,391,29,ink(),NSFontWeightHeavy);
    text([NSString stringWithFormat:@"Волна  %d",game.wave],273,343,15,ink());
    text([NSString stringWithFormat:@"Уничтожено  %d   ·   Боссы  %u",game.score,game.bossWins],273,313,15,ink());
    text([NSString stringWithFormat:@"Монеты  %d   ·   Рекорд  %ld",game.earnedCoins,(long)bestScore],273,283,15,gold());
    button(resultsMenuRect(),@"В главное меню",@"arrow.uturn.backward",true);
}
