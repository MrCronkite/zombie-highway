#import <Foundation/Foundation.h>

@interface GameAudio : NSObject
- (void)playShot;
- (void)playHit;
- (void)playCrash;
- (void)toggleMute;
@end
