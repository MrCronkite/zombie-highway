#pragma once
#include "ChaseCamera.hpp"
#include "GameEntities.hpp"
#include <CoreGraphics/CoreGraphics.h>

void drawCasing(CGContextRef context, const Casing &casing, ChaseCamera camera,
                float roadDistance, float time, bool airborneLayer);
