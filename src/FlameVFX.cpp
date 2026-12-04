#include "FlameVFX.hpp"
#include "GameEntities.hpp"
#include <algorithm>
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

void drawFlamePuff(CGContextRef c, float x, float y, float age, double time) {
    float fade = std::clamp((FlameShot::lifetime-age)/.22f,0.f,1.f);
    float spread = 8+15*age/FlameShot::lifetime;
    for (int i=0; i<6; ++i) {
        float phase = time*18+i*2.39f;
        float offset = std::sin(phase)*spread*(.3f+.12f*i);
        float rise = i*5.2f;
        if (age > .08f)
            plume(c,x+offset,y+rise+10,spread*.83f,spread*1.05f,.52f*fade,true);
        if (i<4)
            plume(c,x+offset*.72f,y+rise,spread*.70f,spread*1.23f,
                  fade*(.87f-.30f*age),false);
        if (i%2==0) ember(c,x+1.6f*offset,y+rise+4,1.3f,.69f*fade);
    }
}

void drawFlameJet(CGContextRef c,float x,float y,double time,float intensity) {
    for (int i=14; i>=0; --i) {
        float t = i/14.f;
        float wobble = std::sin(time*28-i*.85f)*(1.2f+5*t)*t;
        float heat = intensity*(1-.59f*t);
        plume(c,x+wobble,y+i*4.4f,3.8f+7*t,7+7*t,heat,false);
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
