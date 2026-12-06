#import "SkillTreeView.h"
#include "Game.hpp"

namespace {
struct SkillNode {
    NSPoint center;
    NSString *name;
    NSString *icon;
    NSString *description;
};

const SkillNode nodes[] = {
    {{75,283}, @"Крит. шанс", @"scope", @"Каждый уровень даёт +10 процентных пунктов к шансу критического попадания."},
    {{210,408}, @"Сила крита", @"burst.fill", @"Каждый уровень добавляет +1× к множителю критического урона."},
    {{338,408}, @"Рикошет", @"arrow.triangle.turn.up.right.diamond.fill", @"После попадания пуля ищет следующую цель впереди. Уровни увеличивают радиус поиска."},
    {{466,408}, @"Тяжёлые пули", @"arrow.up.circle.fill", @"Каждый уровень добавляет +1 к урону пуль пулемёта."},
    {{210,283}, @"Темп огня", @"bolt.fill", @"Каждый уровень увеличивает скорострельность пулемёта на 20%."},
    {{338,283}, @"Скорость пуль", @"hare.fill", @"Каждый уровень увеличивает скорость пуль на 25%."},
    {{466,283}, @"Пробитие", @"arrow.up.to.line", @"Пуля может пройти через первого зомби и попасть во второго."},
    {{210,158}, @"Поджог", @"flame.fill", @"Пули поджигают зомби. Огонь наносит урон в течение 2–4 секунд в зависимости от уровня."},
    {{338,158}, @"Замедление", @"snowflake", @"Зомби двигаются медленнее в течение 2–4 секунд после попадания."},
    {{466,158}, @"Награда", @"dollarsign.circle.fill", @"За убийство из пулемёта каждый уровень приносит по одной дополнительной монете."},
};
static_assert(sizeof(nodes)/sizeof(*nodes) == Game::machineSkillCount);

NSColor *color(CGFloat r, CGFloat g, CGFloat b) {
    return [NSColor colorWithCalibratedRed:r green:g blue:b alpha:1];
}

NSDictionary *textStyle(CGFloat size, NSColor *ink, NSFontWeight weight) {
    return @{NSFontAttributeName:[NSFont systemFontOfSize:size weight:weight],NSForegroundColorAttributeName:ink};
}

void label(NSString *text, NSPoint at, CGFloat size, NSColor *ink, NSFontWeight weight = NSFontWeightRegular) {
    [text drawAtPoint:at withAttributes:textStyle(size,ink,weight)];
}

void centered(NSString *text, NSPoint at, CGFloat size, NSColor *ink, NSFontWeight weight) {
    NSDictionary *attrs = textStyle(size,ink,weight);
    NSSize textSize = [text sizeWithAttributes:attrs];
    [text drawAtPoint:NSMakePoint(at.x-textSize.width/2,at.y-textSize.height/2) withAttributes:attrs];
}

void panel(NSRect rect, NSColor *fill, NSColor *edge, CGFloat radius) {
    NSBezierPath *path = [NSBezierPath bezierPathWithRoundedRect:rect xRadius:radius yRadius:radius];
    [fill setFill];
    [path fill];
    [edge setStroke];
    [path stroke];
}

void circle(NSPoint point, CGFloat radius, NSColor *fill, NSColor *stroke = nil) {
    NSBezierPath *path = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(point.x-radius,point.y-radius,2*radius,2*radius)];
    if (fill) { [fill setFill]; [path fill]; }
    if (stroke) { [stroke setStroke]; path.lineWidth=1.5; [path stroke]; }
}
}

NSRect skillBackRect() { return NSMakeRect(32,23,165,36); }
NSRect skillResetRect() { return NSMakeRect(594,23,174,36); }
NSRect skillPurchaseRect() { return NSMakeRect(566,116,188,43); }

int skillNodeAtPoint(NSPoint point) {
    for (int i=0; i<Game::machineSkillCount; ++i) {
        NSPoint center = nodes[i].center;
        if (std::hypot(point.x-center.x,point.y-center.y) <= 29 ||
            NSPointInRect(point,NSMakeRect(center.x-54,center.y-53,108,24))) return i;
    }
    return -1;
}

void drawSkillTree(const Game &game, int selected) {
    NSColor *ink = color(.88,.92,.93);
    NSColor *muted = color(.53,.63,.66);
    NSColor *gold = color(.98,.70,.34);
    NSColor *cold = color(.38,.80,.80);
    NSColor *edge = color(.18,.28,.31);
    static NSGradient *background = [[NSGradient alloc] initWithStartingColor:color(.025,.055,.065)
        endingColor:color(.07,.14,.16)];
    [background drawInRect:NSMakeRect(0,0,800,600) angle:90];

    label(@"НАВЫКИ ПУЛЕМЁТА",NSMakePoint(32,542),29,ink,NSFontWeightHeavy);
    label(@"Выбери узел, чтобы увидеть эффект и условия открытия.",NSMakePoint(34,516),13,muted);
    panel(NSMakeRect(595,520,173,52),color(.105,.18,.19),edge,9);
    label(@"ОЧКИ НАВЫКОВ",NSMakePoint(610,541),10,muted,NSFontWeightBold);
    label([NSString stringWithFormat:@"%02d",game.skillPoints],NSMakePoint(713,528),26,gold,NSFontWeightHeavy);

    panel(NSMakeRect(32,83,499,409),color(.043,.082,.096),edge,12);
    CGContextRef c = NSGraphicsContext.currentContext.CGContext;
    CGContextSetRGBStrokeColor(c,.58,.82,.83,.09);
    CGContextSetLineWidth(c,.5);
    for (int x=47; x<530; x+=18) {
        CGContextMoveToPoint(c,x,89);
        CGContextAddLineToPoint(c,x,486);
    }
    for (int y=96; y<484; y+=18) {
        CGContextMoveToPoint(c,38,y);
        CGContextAddLineToPoint(c,525,y);
    }
    CGContextStrokePath(c);
    label(@"УРОН",NSMakePoint(174,450),11,muted,NSFontWeightBold);
    label(@"ТЕМП СТРЕЛЬБЫ",NSMakePoint(174,325),11,muted,NSFontWeightBold);
    label(@"ЭФФЕКТЫ ПУЛЬ",NSMakePoint(174,200),11,muted,NSFontWeightBold);

    for (int i=1; i<Game::machineSkillCount; ++i) {
        int parent = Game::machineSkillPrerequisite(i);
        NSPoint start = nodes[parent].center, finish = nodes[i].center;
        NSBezierPath *link = [NSBezierPath bezierPath];
        [link moveToPoint:start];
        if (start.y != finish.y) {
            [link lineToPoint:NSMakePoint(start.x+46,start.y)];
            [link lineToPoint:NSMakePoint(start.x+73,finish.y)];
        }
        [link lineToPoint:finish];
        [game.machineSkills[i] > 0 ? gold : game.machineSkillUnlocked(i) ? cold : edge setStroke];
        link.lineWidth = 2;
        [link stroke];
    }
    for (int i=0; i<Game::machineSkillCount; ++i) {
        int level = game.machineSkills[i], max = Game::machineSkillMax(i);
        bool unlocked = game.machineSkillUnlocked(i);
        NSColor *accent = level ? gold : unlocked ? cold : edge;
        NSPoint center = nodes[i].center;
        if (i == selected) circle(center,31,[accent colorWithAlphaComponent:.20],ink);
        circle(center,24,level ? color(.29,.20,.10) : color(.075,.13,.15),accent);
        NSImage *icon = [NSImage imageWithSystemSymbolName:unlocked ? nodes[i].icon : @"lock.fill"
                                 accessibilityDescription:nodes[i].name];
        NSColor *symbolColor = unlocked ? (level ? gold : cold) : muted;
        icon = [icon imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithPaletteColors:@[symbolColor]]];
        [icon drawInRect:NSMakeRect(center.x-9,center.y-7,18,18)];
        for (int pip=0; pip<max; ++pip)
            circle(NSMakePoint(center.x+(pip-(max-1)*.5)*7,center.y-15),2,pip<level ? gold : edge);
        centered(nodes[i].name,NSMakePoint(center.x,center.y-39),11,unlocked ? ink : muted,NSFontWeightSemibold);
    }

    panel(NSMakeRect(551,83,217,409),color(.065,.115,.134),edge,12);
    int level = game.machineSkills[selected], max = Game::machineSkillMax(selected);
    bool unlocked = game.machineSkillUnlocked(selected);
    bool canBuy = unlocked && level < max && game.skillPoints > 0;
    label(@"ВЫБРАННЫЙ УЗЕЛ",NSMakePoint(569,459),10,muted,NSFontWeightBold);
    label(nodes[selected].name,NSMakePoint(569,421),20,ink,NSFontWeightBold);
    label([NSString stringWithFormat:@"УРОВЕНЬ %d / %d",level,max],NSMakePoint(570,395),11,gold,NSFontWeightBold);
    [nodes[selected].description drawWithRect:NSMakeRect(569,318,178,61)
          options:NSStringDrawingUsesLineFragmentOrigin attributes:textStyle(13,ink,NSFontWeightRegular)];
    NSString *requirement = unlocked ? (level == max ? @"Достигнут максимальный уровень." :
                            game.skillPoints == 0 ? @"Все очки распределены." : @"Следующий уровень стоит 1 очко.") :
        [NSString stringWithFormat:@"Нужен 1-й уровень навыка «%@».",nodes[Game::machineSkillPrerequisite(selected)].name];
    [requirement drawWithRect:NSMakeRect(569,225,178,65) options:NSStringDrawingUsesLineFragmentOrigin
                   attributes:textStyle(12,muted,NSFontWeightRegular)];
    panel(skillPurchaseRect(),canBuy ? gold : color(.12,.19,.20),edge,7);
    centered(canBuy ? @"Улучшить  ·  1 очко" : !unlocked ? @"Навык закрыт" : level == max ? @"Изучено полностью" : @"Нет очков",
             NSMakePoint(NSMidX(skillPurchaseRect()),NSMidY(skillPurchaseRect())),
             13,canBuy ? color(.10,.075,.04) : muted,NSFontWeightBold);

    circle(NSMakePoint(240,42),4,gold);
    label(@"Изучен",NSMakePoint(250,35),11,muted);
    circle(NSMakePoint(328,42),4,cold);
    label(@"Доступен",NSMakePoint(338,35),11,muted);
    circle(NSMakePoint(423,42),4,edge);
    label(@"Закрыт",NSMakePoint(433,35),11,muted);
    panel(skillBackRect(),color(.09,.15,.17),edge,7);
    centered(@"‹  Главное меню",NSMakePoint(114,41),13,ink,NSFontWeightSemibold);
    panel(skillResetRect(),color(.14,.125,.11),color(.33,.25,.17),7);
    centered(@"Сбросить навыки",NSMakePoint(681,41),13,gold,NSFontWeightSemibold);
}
