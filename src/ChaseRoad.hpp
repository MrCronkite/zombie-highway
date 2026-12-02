#pragma once
#import <Cocoa/Cocoa.h>
#include "ChaseCamera.hpp"
#include <vector>

class ChaseRoad {
public:
    void load(NSImage *texture);
    void draw(CGContextRef context, ChaseCamera camera, float distance);
private:
    static constexpr int width = 800, height = ChaseCamera::horizon, textureHeight = 1200;
    std::vector<uint32_t> texture, frame;
};
