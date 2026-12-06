#import <Foundation/Foundation.h>

@interface GameAudio : NSObject
@property (nonatomic, readonly) BOOL muted;
- (void)playShot:(int)weapon;
- (void)playHitAtVolume:(float)volume;
- (void)playCrash;
- (void)toggleMute;
- (void)setMenuMusic:(BOOL)menu;
@end
