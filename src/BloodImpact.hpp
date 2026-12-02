#pragma once
#include "GameEntities.hpp"
#include "ChaseCamera.hpp"
#include <CoreGraphics/CoreGraphics.h>

void drawBloodImpact(CGContextRef context, const Impact &hit);
void drawBloodStain(CGContextRef context, ChaseCamera camera, const BloodStain &stain,
                    float roadDistance, float animationTime);
