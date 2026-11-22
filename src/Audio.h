#import <Foundation/Foundation.h>

@interface GameAudio : NSObject
- (void)playShot:(int)weapon;
- (void)playHit;
- (void)playCrash;
- (void)toggleMute;
@end
