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
    for (NSString *name in @[@"app_icon.png", @"car.png", @"muzzle_flash.png", @"laser_beam.png",
                              @"zombie.png", @"zombie_step.png", @"zombie_hit.png", @"zombie_armored.png",
                              @"flame_01.png", @"flame_02.png", @"flame_03.png"]) {
        assert(loadSprite(name));
    }
    NSRect bounds = NSZeroRect;
    CGImageRef image = [boss CGImageForProposedRect:&bounds context:nil hints:nil];
    assert(image && CGImageGetWidth(image) <= 384 && CGImageGetHeight(image) <= 384);
    bounds = NSZeroRect;
    image = [bullet CGImageForProposedRect:&bounds context:nil hints:nil];
    assert(image && CGImageGetWidth(image) <= 128 && CGImageGetHeight(image) <= 128);
    constexpr int height = 1200;
    for (int boundary = -3; boundary <= 3; ++boundary) {
        int row = boundary * height;
        assert(roadTextureRow(row - 1, height) == roadTextureRow(row, height));
        assert(roadTextureRow(row + height, height) != roadTextureRow(row, height));
    }
    std::cout << "Sprite and road tiling tests passed\n";
} }
