#pragma once
#include <CoreGraphics/CoreGraphics.h>

void drawBurningZombie(CGContextRef context, float x, float y, float scale, double time, float intensity);
void drawFlamePuff(CGContextRef context, float x, float y, float age, double time);
void drawFlameJet(CGContextRef context, float x, float y, double time, float intensity);
