#pragma once
#import <Cocoa/Cocoa.h>

struct Game;

NSRect skillBackRect();
NSRect skillResetRect();
NSRect skillPurchaseRect();
int skillNodeAtPoint(NSPoint point);
void drawSkillTree(const Game &game, int selected);
