#include "BloodImpact.hpp"
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>

namespace {
constexpr float tau = 6.283185f;

struct Pattern {
    uint32_t seed;
    Pattern(float x, float y)
        : seed(static_cast<uint32_t>(std::abs(x)*31 + std::fmod(std::abs(y), 100000.f)*911)) {}
    float next() {
        seed = seed * 1664525u + 1013904223u;
        return float(seed >> 8) / 16777216.f;
    }
};

void blob(CGContextRef context, const std::array<CGPoint, 16> &rim) {
    const auto mid = [](CGPoint a, CGPoint b) {
        return CGPointMake((a.x+b.x)*.5, (a.y+b.y)*.5);
    };
    CGPoint start = mid(rim.back(),rim.front());
    CGContextBeginPath(context);
    CGContextMoveToPoint(context,start.x,start.y);
    for (size_t i = 0; i < rim.size(); ++i) {
        CGPoint end = mid(rim[i], rim[(i+1)%rim.size()]);
        CGContextAddQuadCurveToPoint(context,rim[i].x,rim[i].y,end.x,end.y);
    }
    CGContextClosePath(context);
    CGContextFillPath(context);
}
}

void drawBloodImpact(CGContextRef context, const Impact &hit) {
    const float age = 1 - std::clamp(hit.time / Impact::duration, 0.f, 1.f);
    const float fade = std::min(1.f, (1-age) * 2.8f);
    const float scale = (hit.fatal ? 1.65f : 1.f) * (hit.boss ? 1.5f : 1.f);
    Pattern pattern(hit.x,hit.y);

    // Несколько полупрозрачных облачков вместо одной симметричной вспышки.
    for (int i = 0; i < 13; ++i) {
        float x = hit.x + scale*(pattern.next()-.5f)*(17+58*age);
        float y = hit.y + scale*(pattern.next()*(16+30*age)-5);
        float diameter = scale*(4+9*pattern.next())*(1+1.6f*age);
        CGContextSetRGBFillColor(context,.32,.018,.024,.20f*fade*(1-age));
        CGContextFillEllipseInRect(context,CGRectMake(x-diameter/2,y-diameter/2,diameter,diameter));
    }
    // Основная масса летит в стороны и вперёд. Мелкие капли быстро темнеют и падают.
    for (int i = 0; i < (hit.fatal ? 45 : 28); ++i) {
        float angle = tau*pattern.next();
        float speed = 16+74*pattern.next();
        float radius = scale*(.55f+2.55f*std::pow(pattern.next(),2.f))*(1-.37f*age);
        float distance = scale*(4+speed*age);
        float x = hit.x + distance*std::cos(angle);
        float y = hit.y + distance*std::sin(angle) + scale*(4+30*age-53*age*age);
        float red = .28f+.42f*pattern.next();
        CGContextSaveGState(context);
        CGContextTranslateCTM(context,x,y);
        CGContextRotateCTM(context,angle);
        CGContextSetRGBFillColor(context,red,.012,.025,fade*.9);
        float length = radius*(1.15f+1.65f*(1-age));
        CGContextFillEllipseInRect(context,CGRectMake(-length,-radius,length*2,radius*2));
        if (radius > 1.3f) {
            CGContextSetRGBFillColor(context,.85,.19,.18,fade*.36);
            CGContextFillEllipseInRect(context,CGRectMake(-length*.5f,radius*.14f,length*.58f,radius*.34f));
        }
        CGContextRestoreGState(context);
    }
}

void drawBloodStain(CGContextRef context, ChaseCamera camera, const BloodStain &stain,
                    float roadDistance, float animationTime) {
    float y = stain.roadY - roadDistance;
    if (y < -90 || y > 1600) return;
    float growth = std::clamp((animationTime-stain.createdAt-.05f)/.22f,0.f,1.f);
    if (growth <= 0) return;
    float size = stain.size*(.65f+.35f*growth);
    Pattern pattern(stain.x,stain.roadY);
    auto project = [&](float dx, float dy) {
        float depth = y + dy*size;
        return CGPointMake(camera.x(stain.x + dx*size,depth),camera.screenY(depth));
    };
    std::array<CGPoint,16> rim;
    for (int i = 0; i < int(rim.size()); ++i) {
        float angle = tau*i/rim.size();
        float radius = .65f+.55f*pattern.next();
        rim[i] = project(std::cos(angle)*13*radius,std::sin(angle)*24*radius);
    }
    CGContextSetRGBFillColor(context,.29,.014,.026,.87f*growth);
    blob(context,rim);

    // Мелкие пятна лежат в плоскости дороги и сжимаются к горизонту.
    for (int i = 0; i < 22; ++i) {
        float angle = tau*pattern.next();
        float spread = 8+29*pattern.next();
        float x = spread*std::cos(angle);
        float dy = 1.55f*spread*std::sin(angle)+7;
        float radius = .55f+2.9f*pattern.next();
        CGPoint bottom = project(x-radius,dy-radius*1.4f);
        CGPoint top = project(x+radius,dy+radius*1.4f);
        CGContextSetRGBFillColor(context,.34+.14*pattern.next(),.014,.028,.76f*growth);
        CGContextFillEllipseInRect(context,CGRectMake(bottom.x,bottom.y,std::max(.7,top.x-bottom.x),
                                                      std::max(.65,top.y-bottom.y)));
    }
}
