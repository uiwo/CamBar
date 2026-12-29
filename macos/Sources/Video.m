#import "Video.h"
#import <VLCKit/VLCKit.h>

@implementation Video {
    VLCVideoView *_view;
    VLCMediaPlayer *_player;
}

// 只在用户点播时加载框架，让菜单栏启动不依赖视频和图形初始化。
- (instancetype)initWithHost:(NSView *)host {
    if (!(self = [super init])) return nil;
    NSURL *base = NSBundle.mainBundle.privateFrameworksURL;
    NSBundle *kit = [NSBundle bundleWithURL:[base URLByAppendingPathComponent:@"VLCKit.framework"]];
    // 在共享实例初始化前禁用音频，避免静音预览也等待 CoreAudio 枚举外接设备。
    [NSUserDefaults.standardUserDefaults setObject:@[@"--vout=macosx", @"--no-audio",
        @"--aout=dummy", @"--no-video-title-show", @"--quiet", @"--stats"] forKey:@"VLCParams"];
    if (![kit load]) return nil;
    _view = [[NSClassFromString(@"VLCVideoView") alloc] initWithFrame:host.bounds];
    _player = [[NSClassFromString(@"VLCMediaPlayer") alloc] initWithVideoView:_view];
    if (!_view || !_player) return nil;
    _view.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    _view.fillScreen = NO;
    _view.backColor = NSColor.blackColor;
    [host addSubview:_view];
    return self;
}

- (void)play:(NSURL *)url user:(NSString *)user password:(NSString *)password {
    VLCMedia *media = [NSClassFromString(@"VLCMedia") mediaWithURL:url];
    [media addOption:@":rtsp-tcp"];
    [media addOption:@":network-caching=350"];
    [media addOption:@":no-audio"];
    // 密码单独交给播放器，不拼入 URL。
    if (password.length) {
        [media addOption:[@":rtsp-user=" stringByAppendingString:user]];
        [media addOption:[@":rtsp-pwd=" stringByAppendingString:password]];
    }
    _player.media = media;
    [_player play];
}

- (BOOL)failed {
    VLCMediaPlayerState state = _player.state;
    return state == VLCMediaPlayerStateError || state == VLCMediaPlayerStateEnded;
}

- (NSInteger)frames { return _player.media.statistics.displayedPictures; }
- (CGSize)size { return _player.videoSize; }

- (void)stop {
    [_view removeFromSuperview];
    VLCMediaPlayer *player = _player;
    _player = nil;
    // 断开 RTSP 有时需等待网络超时，避免阻塞窗口关闭。
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        [player stop];
        dispatch_async(dispatch_get_main_queue(), ^{ player.drawable = nil; });
    });
}
@end
