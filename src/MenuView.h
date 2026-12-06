#pragma once
#import <Cocoa/Cocoa.h>

struct Game;

enum class MainAction { Start, Skills, Sound, Paint, Quit, None };
MainAction mainActionAt(NSPoint point);
inline constexpr int workshopTabCount = 2;
NSRect workshopTabRect(int index);
NSRect workshopCardRect(int index);
NSRect workshopResumeRect();
NSRect workshopExitRect();
NSRect leaveCancelRect();
NSRect leaveConfirmRect();
NSRect resultsMenuRect();

void drawMainMenu(NSImage *background, NSInteger bestScore, int points, bool muted, bool bluePaint);
void drawWorkshop(const Game &game, int tab, bool confirmExit);
void drawRunResults(const Game &game, NSInteger bestScore);
