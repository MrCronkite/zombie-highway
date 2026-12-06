#include "FlameVFX.hpp"
#include <cmath>

namespace {
CGGradientRef gradient(const CGFloat *colors) {
    CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();
    CGGradientRef result = CGGradientCreateWithColorComponents(rgb,colors,nullptr,3);
    CGColorSpaceRelease(rgb);
    return result;
}

void plume(CGContextRef c, float x, float y, float rx, float ry, float opacity, bool smoke) {
    static const CGFloat heatStops[] = {1,.91,.62,.97, 1,.33,.045,.78, .65,.06,.008,0};
    static const CGFloat smokeStops[] = {.12,.11,.105,.65, .21,.19,.175,.42, .30,.29,.26,0};
    static CGGradientRef heat = gradient(heatStops);
    static CGGradientRef soot = gradient(smokeStops);
    CGContextSaveGState(c);
    CGContextTranslateCTM(c,x,y);
    CGContextScaleCTM(c,rx,ry);
    CGContextSetAlpha(c,opacity);
    CGContextDrawRadialGradient(c,smoke ? soot : heat,CGPointZero,0,CGPointZero,1,0);
    CGContextRestoreGState(c);
}

void ember(CGContextRef c, float x, float y, float size, float opacity) {
    CGContextSetRGBFillColor(c,1,.59,.19,opacity);
    CGContextFillEllipseInRect(c,CGRectMake(x-size*.5f,y,size,size*1.8f));
}
}

void drawBurningZombie(CGContextRef c,float x,float y,float scale,double time,float intensity) {
    for (int i=0; i<10; ++i) {
        float t = std::fmod(time*(i%2 ? 1.53 : 1.94)+i*.173,1.);
        float base = std::sin(i*2.4f)*10;
        float sway = std::sin(time*8+i*1.7f)*t;
        float rise = -13+t*55;
        float px = x+(base+sway*9)*scale;
        float py = y+rise*scale;
        if (t>.23f) plume(c,px,py+10*scale,(6+7*t)*scale,10*scale,
                          intensity*(1-t)*.56f,true);
        if (t<.77f) plume(c,px,py,(5+2*t)*scale,(8+7*t)*scale,
                          intensity*(1-t)*.93f,false);
        if (i%2==0) ember(c,px+sway*6*scale,py+13*scale,scale,
                          intensity*(1-t));
    }
}
