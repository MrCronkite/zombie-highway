#include "CasingVFX.hpp"
#include <cmath>

void drawCasing(CGContextRef context, const Casing &casing, ChaseCamera camera,
                float roadDistance, float time, bool airborneLayer) {
    const float age = time-casing.emittedAt;
    const bool airborne = age < Casing::flight+Casing::bounce;
    if (age < 0 || airborne != airborneLayer) return;

    const float flight = std::min(age/Casing::flight,1.f);
    const float bounce = std::clamp((age-Casing::flight)/Casing::bounce,0.f,1.f);
    const float z = 43.f*(1.f-flight*flight)+22.f*bounce*(1-bounce);
    const float depth = casing.groundY(age,roadDistance);
    const float x = camera.x(casing.x+casing.side*(49*flight+8*bounce),depth);
    const float ground = camera.screenY(depth);
    const float scale = camera.scale(depth);
    const float angle = casing.side*(.4f+5.9f*flight+1.8f*bounce);

    CGContextSetRGBFillColor(context,.04,.027,.014,.38f-.004f*z);
    CGContextFillEllipseInRect(context,CGRectMake(x-5*scale,ground-1.6f*scale,10*scale,3.2f*scale));
    CGContextSaveGState(context);
    CGContextTranslateCTM(context,x,ground+z*scale);
    CGContextRotateCTM(context,angle);
    CGContextScaleCTM(context,scale,scale);
    // Корпус с латунным бликом, утолщённое донце и тёмное открытое горлышко.
    CGContextSetRGBFillColor(context,.30,.15,.046,1);
    CGContextFillRect(context,CGRectMake(-5,-1.7,9.5,3.4));
    CGContextSetRGBFillColor(context,.70,.42,.13,1);
    CGContextFillRect(context,CGRectMake(-4.3,-1.35,8.5,2.4));
    CGContextSetRGBFillColor(context,1,.77,.34,1);
    CGContextFillRect(context,CGRectMake(-4,.46,7.8,.81));
    CGContextSetRGBFillColor(context,.42,.24,.055,1);
    CGContextFillRect(context,CGRectMake(-5.4,-1.9,1.3,3.8));
    CGContextSetRGBFillColor(context,.94,.65,.25,1);
    CGContextFillEllipseInRect(context,CGRectMake(3.55,-1.85,2.1,3.7));
    CGContextSetRGBFillColor(context,.18,.085,.025,1);
    CGContextFillEllipseInRect(context,CGRectMake(4,-1.28,1.23,2.56));
    CGContextRestoreGState(context);
}
