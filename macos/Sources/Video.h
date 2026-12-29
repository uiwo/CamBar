#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN
// 每次打开窗口使用独立的播放会话。
@interface Video : NSObject
- (nullable instancetype)initWithHost:(NSView *)host;
- (void)play:(NSURL *)url user:(NSString *)user password:(NSString *)password;
@property (readonly) BOOL failed;
@property (readonly) NSInteger frames;
@property (readonly) CGSize size;
- (void)stop;
@end
NS_ASSUME_NONNULL_END
