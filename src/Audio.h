#import <Foundation/Foundation.h>

@interface GameAudio : NSObject
- (void)playShot:(int)weapon;
- (void)playHitAtVolume:(float)volume;
- (void)playCrash;
- (void)toggleMute;
@end
