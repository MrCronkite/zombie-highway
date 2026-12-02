#import "ChaseRoad.hpp"
#include "RoadTiling.hpp"
#include <cmath>

void ChaseRoad::load(NSImage *source) {
    NSRect bounds = NSZeroRect;
    CGImageRef image = [source CGImageForProposedRect:&bounds context:nil hints:nil];
    if (!image) return;
    texture.resize(width * textureHeight);
    frame.resize(width * height);
    CGColorSpaceRef rgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef bitmap = CGBitmapContextCreate(texture.data(), width, textureHeight, 8, width*4,
                                               rgb, kCGImageAlphaPremultipliedLast);
    CGContextDrawImage(bitmap, CGRectMake(0,0,width,textureHeight), image);
    CGContextRelease(bitmap);
    CGColorSpaceRelease(rgb);
}

void ChaseRoad::draw(CGContextRef context, ChaseCamera camera, float distance) {
    if (texture.empty()) return;
    // Обратная проекция полосы земли. Шаг выборки постоянен в пределах одной строки.
    for (int row=0; row<height; ++row) {
        float ground = camera.groundY(height-row-.5f);
        float invScale = 1.f/camera.scale(ground);
        float worldX = (.5f-camera.x(0,ground))*invScale;
        int tileRow = int(std::floor(std::fmod(ground+distance, 2*textureHeight)));
        int y = roadTextureRow(tileRow,textureHeight);
        const uint32_t *line = texture.data() + (textureHeight-1-y)*width;
        for (int x=0; x<width; ++x, worldX+=invScale) {
            int col = int(worldX);
            // За пределами тайла повторяем только землю с обочин.
            if (col<0) col=(-col)%64;
            if (col>=width) col=width-1-col%64;
            frame[row*width+x]=line[col];
        }
    }
    CGColorSpaceRef rgb=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef bitmap=CGBitmapContextCreate(frame.data(),width,height,8,width*4,rgb,kCGImageAlphaPremultipliedLast);
    CGImageRef image=CGBitmapContextCreateImage(bitmap);
    CGContextDrawImage(context,CGRectMake(0,0,width,height),image);
    CGImageRelease(image);
    CGContextRelease(bitmap);
    CGColorSpaceRelease(rgb);
}
