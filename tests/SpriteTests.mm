#import <Cocoa/Cocoa.h>
#import "../src/SpriteLoader.h"
#include "../src/RoadTiling.hpp"
#include <cassert>
#include <iostream>

int main() { @autoreleasepool {
    NSImage *road = loadSprite(@"road.png");
    NSImage *menu = loadSprite(@"menu_background.png");
    NSImage *boss = loadSprite(@"zombie_boss.png");
    NSImage *bullet = loadSprite(@"bullet.png");
    assert(road && menu && boss && bullet);
    NSRect bounds = NSZeroRect;
    CGImageRef image = [boss CGImageForProposedRect:&bounds context:nil hints:nil];
    assert(image && CGImageGetWidth(image) <= 384 && CGImageGetHeight(image) <= 384);
    bounds = NSZeroRect;
    image = [bullet CGImageForProposedRect:&bounds context:nil hints:nil];
    assert(image && CGImageGetWidth(image) <= 128 && CGImageGetHeight(image) <= 128);
    for (int i = 0; i < 100; ++i) assert(roadTileFlipped(i) != roadTileFlipped(i + 1));
    std::cout << "Sprite and road tiling tests passed\n";
} }
