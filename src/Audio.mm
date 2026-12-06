#import "Audio.h"
#import "SpriteLoader.h"
#import <AVFoundation/AVFoundation.h>

@interface GameAudio ()
@property (strong) AVAudioPlayer *music;
@property (strong) NSArray<NSArray<AVAudioPlayer *> *> *weapons;
@property (strong) NSArray<AVAudioPlayer *> *hits;
@property (strong) NSArray<AVAudioPlayer *> *crashes;
@property (nonatomic, readwrite) BOOL muted;
@end

static const float MenuMusicVolume = .55f;
static const float RunMusicVolume = .25f;

@implementation GameAudio
- (AVAudioPlayer *)player:(NSString *)name volume:(float)volume {
    NSURL *url = assetURL([@"audio/" stringByAppendingString:name]);
    if (!url) return nil;
    AVAudioPlayer *player = [[AVAudioPlayer alloc] initWithContentsOfURL:url error:nil];
    player.volume = volume;
    [player prepareToPlay];
    return player;
}
- (NSArray<AVAudioPlayer *> *)pool:(NSString *)name volume:(float)volume {
    NSMutableArray *players = [NSMutableArray array];
    for (int i = 0; i < 4; ++i) {
        AVAudioPlayer *player = [self player:name volume:volume];
        if (player) [players addObject:player];
    }
    return players;
}
- (instancetype)init {
    if ((self = [super init])) {
        _music = [self player:@"music.wav" volume:MenuMusicVolume];
        _music.numberOfLoops = -1;
        _weapons = @[[self pool:@"shot.wav" volume:.45], [self pool:@"double.wav" volume:.70], [self pool:@"shotgun.wav" volume:.5]];
        _hits = [self pool:@"hit.wav" volume:.5];
        _crashes = [self pool:@"crash.wav" volume:.6];
        _muted = [[NSUserDefaults standardUserDefaults] boolForKey:@"ZombieHighwayMuted"];
        if (!_muted) [_music play];
    }
    return self;
}
- (void)playFrom:(NSArray<AVAudioPlayer *> *)players {
    if (self.muted) return;
    // Несколько экземпляров дают эффектам накладываться друг на друга.
    for (AVAudioPlayer *player in players) if (!player.playing) { player.currentTime = 0; [player play]; return; }
}
- (void)playShot:(int)weapon { if (weapon >= 0 && weapon < (int)self.weapons.count) [self playFrom:self.weapons[weapon]]; }
- (void)playHitAtVolume:(float)volume {
    if (self.muted) return;
    for (AVAudioPlayer *player in self.hits) {
        if (player.playing) continue;
        player.volume = volume;
        player.currentTime = 0;
        [player play];
        return;
    }
}
- (void)playCrash { [self playFrom:self.crashes]; }
- (void)setMenuMusic:(BOOL)menu {
    [self.music setVolume:menu ? MenuMusicVolume : RunMusicVolume fadeDuration:.25];
}
- (void)toggleMute {
    self.muted = !self.muted;
    [[NSUserDefaults standardUserDefaults] setBool:self.muted forKey:@"ZombieHighwayMuted"];
    if (self.muted) [self.music pause]; else [self.music play];
    if (self.muted) {
        for (NSArray *pool in self.weapons) for (AVAudioPlayer *p in pool) [p stop];
        for (NSArray *pool in @[self.hits, self.crashes]) for (AVAudioPlayer *p in pool) [p stop];
    }
}
@end
