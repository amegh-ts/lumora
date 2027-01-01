// The whole contract between Lumora and the Live TV plugin. Both are built against this header and
// share no Swift code at run time, so a plugin keeps working across app updates until
// LUMORA_PLUGIN_API_VERSION changes. Raise it whenever something here is changed or removed.
#import <AppKit/AppKit.h>

#define LUMORA_PLUGIN_API_VERSION 1

NS_ASSUME_NONNULL_BEGIN

/// One player window, as the plugin sees it.
NS_SWIFT_UI_ACTOR
@protocol LumoraPlayerHost <NSObject>
/// True while the item on screen was started with playChannel.
@property (nonatomic, readonly) BOOL isPlayingChannel;
@property (nonatomic, readonly, nullable) NSWindow *playerWindow;
- (void)playChannel:(NSURL *)url title:(NSString *)title userAgent:(nullable NSString *)userAgent referrer:(nullable NSString *)referrer;
/// A brief message at the top of the player.
- (void)showMessage:(NSString *)text symbol:(NSString *)symbol duration:(NSTimeInterval)duration;
/// The error card on the start screen.
- (void)showPlaybackError:(NSString *)text;
/// Turns Previous/Next into channel down/up, named after the neighbouring channels.
- (void)setChannelMode:(BOOL)on previousName:(nullable NSString *)previous nextName:(nullable NSString *)next;
/// The plugin hid or showed its panel; the app moves the controls out of its way.
- (void)channelPanelDidChange:(BOOL)visible;
- (void)leaveMiniPlayer;
- (void)releaseFreeMemory;
@end

/// Live TV in one player window. The app places the two views and forwards menus and keys.
NS_SWIFT_UI_ACTOR
@protocol LumoraLiveTVPlayer <NSObject>
@property (nonatomic, readonly) NSView *panelView;
@property (nonatomic, readonly) NSView *bannerView;
@property (nonatomic, readonly) BOOL isPanelVisible;
@property (nonatomic, readonly) BOOL canGoToPreviousChannel;
@property (nonatomic, readonly) BOOL isCurrentChannelFavourite;
- (void)setPanelVisible:(BOOL)visible;
- (void)showAddListSheet;
/// A channel list the app already downloaded from `url`. False when it has no channels.
- (void)addChannelListFrom:(NSURL *)url data:(NSData *)data completion:(void (^)(BOOL added))completion;
/// +1 is channel up, -1 channel down.
- (void)stepChannel:(NSInteger)delta;
- (void)goToPreviousChannel;
- (void)toggleFavourite;
- (void)showChannelInfo;
/// False when there are no channels, so the key keeps its normal meaning.
- (BOOL)enterDigit:(NSString *)digit;
- (void)channelDidStartLoading;
- (void)channelDidLoad;
- (void)channelDidFail;
/// Something other than a channel was opened, or playback stopped.
- (void)playbackDidLeaveChannels;
/// The window is closing or the plugin is being removed.
- (void)tearDown;
@end

NS_SWIFT_UI_ACTOR
@protocol LumoraLiveTVPlugin <NSObject>
/// The plugin keeps only a weak reference to the host.
- (id<LumoraLiveTVPlayer>)makePlayerForHost:(id<LumoraPlayerHost>)host;
@end

// Exported by the plugin library:
//   int32_t lumora_plugin_api_version(void);
//   void *lumora_live_tv_plugin(void);      // a retained id<LumoraLiveTVPlugin>; call on the main thread

NS_ASSUME_NONNULL_END
