#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#import <SafariServices/SafariServices.h>
#import "BHIManager.h"
#import "SecurityViewController.h"
#import "BHDownload.h"
#import "BHMultipleDownload.h"
#import "JGProgressHUD/JGProgressHUD.h"
#import <Photos/Photos.h>
#import "Settings/ViewController.h"
#import "Settings/PlaybackSpeed.h"
#import "BHTLiveRecorder.h"

@interface AppDelegate : NSObject <UIApplicationDelegate>
@end

@interface TTKCommentPanelViewController: UIViewController
@end 

@interface AWEUserNameLabel: UILabel
-(void)addVerifiedIcon:(BOOL)arg1;
@end

@interface TTKProfileRootView: UIView
- (void)addHandleLongPress;
- (void)handleLongPress:(UILongPressGestureRecognizer *)sender;
- (void)bht_updateFollowStatusBadge;
- (void)bht_removeFollowStatusBadge;
- (void)bht_scheduleFollowStatusBadgeRetry;
- (UIView *)bht_findUsernameLabelWithHandle:(NSString *)handle;
@end


@interface BDImageView: UIImageView
- (void)handleLongPress:(UILongPressGestureRecognizer *)sender;
- (void)addHandleLongPress;
- (id)bd_baseImage;
- (NSData *)bd_animatedImageData;
- (BOOL)bht_isCommentSticker;
- (void)image:(UIImage *)image didFinishSavingWithError:(NSError *)error contextInfo:(void *)contextInfo;
@end

@interface UIView (BHTStickerViewer)
- (void)bht_stickerViewerDownloadTapped;
@end

@interface TTTAttributedLabel: UILabel 
- (void)handleLongPress:(UILongPressGestureRecognizer *)sender;
- (void)addHandleLongPress;
@end

@interface AWEPlayInteractionUserAvatarView : UIView
@end

@interface BHTMenuButton : UIButton
@end

@interface AWEPlayInteractionAuthorView: UIView
- (NSString *)emojiForCountryCode:(NSString *)countryCode;
@end
@interface SparkViewController: UIViewController
@property(nonatomic, strong, readwrite) NSURL *originURL;
- (void)didTapCloseButton;
@end

@interface AWEAwemeACLItem: NSObject
- (void)setWatermarkType:(NSUInteger)arg1;
- (NSUInteger)watermarkType;
@end

@interface ACCCreationPublishAction: NSObject
- (BOOL)is_open_hd;
- (void)setIs_open_hd:(BOOL)arg1;
- (BOOL)is_have_hd;
- (void)setIs_have_hd:(BOOL)arg1;
@end

@interface AWEMaskInfoModel
- (BOOL)showMask;
- (void)setShowMask:(BOOL)arg1;
@end

@interface UIView (RCTViewUnmounting)
@property(retain, nonatomic) UIViewController *yy_viewController;
@end
@interface AWECommentPanelCell: UITableView
- (void)onLikeAction:(id)arg1;
- (void)onDislikeAction:(id)arg1;
@end

@interface AWECommentCellLayoutInfo: NSObject
@property (nonatomic, assign) BOOL isTranslateDNTMatched;
@property (nonatomic, assign) BOOL commentTextTranslatable;
@property (nonatomic, assign) BOOL shouldShowCommentTranslationLabel;
@property (nonatomic, assign) BOOL translatingContent;
@end

@interface AWECommentPanelBaseCell: UITableViewCell
@property (nonatomic, strong) UIButton *translateButton;
@property (nonatomic, strong) UIButton *translateNewLineButton;
@property (nonatomic, strong) id comment;
@property (nonatomic, strong) AWECommentCellLayoutInfo *layoutInfo;
- (void)configWithComment:(id)comment;
- (void)didTapTranslateButton;
- (BOOL)commentTextTranslatable;
- (BOOL)shouldShowCommentTranslationLabel;
- (BOOL)translatingContent;
- (BOOL)isAnyPartTranslating;
@end
@interface TikTokFeedTabControl: UIView
@end

@interface AWEFeedVideoButton: UIButton
@property(copy, nonatomic, readwrite) NSString *imageNameString;
@end

@interface AWEURLModel : NSObject
@property(retain, nonatomic) NSArray* originURLList;
@property(retain, nonatomic) NSArray* urlList;
- (NSURL *)recommendUrl;
- (NSURL *)bestURLtoDownload;
- (NSString *)bestURLtoDownloadFormat;
@end

@interface AWEVideoModel : NSObject
@property(readonly, nonatomic) AWEURLModel *playURL;
@property(readonly, nonatomic) AWEURLModel *downloadURL;
@property(readonly, nonatomic) AWEURLModel *originCover;
@property(readonly, nonatomic) AWEURLModel *coverURL;
@property(readonly, nonatomic) AWEURLModel *dynamicCover;
@property(readonly, nonatomic) NSNumber *duration;
@end

@interface AWEMusicModel : NSObject
@property(readonly, nonatomic) AWEURLModel *playURL;
@end

@interface AWEPhotoAlbumPhoto: NSObject
@property(readonly, nonatomic) AWEURLModel *originPhotoURL;
@end

@interface AWEPhotoAlbumModel: NSObject
@property(readonly, nonatomic) NSArray <AWEPhotoAlbumPhoto *> *photos;
@end

@interface AWEAwemeStatisticsModel: NSObject
@property (nonatomic, strong, readwrite) NSNumber *diggCount;
@end

@interface TUXLabel: UILabel 
@end

@interface AWEUserModel: NSObject
@property(nonatomic, copy, readwrite) NSString *bioUrl;
@property(nonatomic, copy, readwrite) NSString *nickname;
@property(nonatomic, copy, readwrite) NSString *signature;
@property(nonatomic, copy, readwrite) NSString *socialName;
@property(nonatomic, copy, readwrite) NSString *uniqueID;
@property(nonatomic, copy, readwrite) NSString *shortID;
@property(nonatomic, assign) NSInteger followStatus;
@property(nonatomic, assign) NSInteger followerStatus;
@property (nonatomic, strong, readwrite) NSNumber *visibleVideosCount;
- (NSNumber *)followerCount;
- (NSNumber *)followingCount;
- (BOOL)isVerify;
- (NSString *)customVerify;
- (BOOL)isMe;
- (BOOL)isCurrentLoginUser;
@end

@interface AWEVideoControlModel : NSObject
- (BOOL)canDragProgressBar;
- (BOOL)showProgressBar;
@end

@interface TTVideoEngine : NSObject
- (void)play;
- (void)pause;
- (void)stop;
- (NSTimeInterval)currentPlaybackTime;
- (NSTimeInterval)duration;
- (void)setCurrentPlaybackTime:(NSTimeInterval)time complete:(void(^)(BOOL success))complete;
- (void)setCurrentPlaybackTime:(NSTimeInterval)time;
- (void)playerIsPrepared;
- (void)playerIsReadyToPlay;
- (void)playerReadyToDisplay;
- (void)playerShowedFirstAVSyncFrame;
- (void)playbackStateDidChange:(NSInteger)state;
@end

@interface AWEPlayInteractionProgressManager : NSObject
- (void)updateProgressSliderWithTime:(double)time totalDuration:(double)duration;
- (void)progressSliderTouchEnded:(id)arg1 isFullScreenSeekGesture:(BOOL)arg2;
- (void)progressSliderValueChanged:(id)arg1;
@end


@interface AWEAwemeModel : NSObject
@property(nonatomic) BOOL isAds;
@property(retain, nonatomic) AWEVideoModel *video;
@property(retain, nonatomic) id music;
@property (nonatomic, copy, readwrite) NSString *itemID;
@property(retain, nonatomic) AWEPhotoAlbumModel *photoAlbum;
@property(nonatomic) NSString *music_songName;
@property(nonatomic) NSString *music_artistName;
@property(nonatomic, strong, readwrite) AWEAwemeModel *currentPlayingStory;
@property (nonatomic, copy, readwrite) NSString *region;
@property (nonatomic, copy, readwrite) NSString *desc; // video caption (46.5.0)
@property (nonatomic, strong, readwrite) AWEAwemeStatisticsModel *statistics;
@property (nonatomic, strong, readwrite) NSNumber *createTime;
@property (nonatomic, strong, readwrite) AWEUserModel *author;
@property (nonatomic, assign, readwrite) BOOL isUserRecommendBigCard;
+ (id)liveStreamURLJSONTransformer;
+ (id)relatedLiveJSONTransformer;
+ (id)rawModelFromLiveRoomModel:(id)arg1;
+ (id)aweLiveRoom_subModelPropertyKey;
- (void)live_callInitWithDictyCategoryMethod:(id)arg1;
- (BOOL)isStory;
- (BOOL)preventDownload;
- (BOOL)allowDownload;
- (BOOL)allowDownloadPhoto;
- (BOOL)allowDownloadWithoutWatermark;
- (BOOL)canDragProgressBar;
- (BOOL)showProgressBar;
- (BOOL)progressBarDraggable;
- (BOOL)progressBarVisible;
@end

@interface AWEUserWorkCollectionViewCell: UICollectionView
@property (nonatomic, strong, readwrite) AWEAwemeModel *model;
- (NSString *)formattedNumber:(NSInteger)number;
- (NSString *)formattedDateStringFromTimestamp:(NSTimeInterval)timestamp;
- (id)contentView;
@end

@interface TTKProfileOtherViewController :UIViewController
@property (nonatomic, strong, readwrite) AWEUserModel *user;
- (void)bht_scheduleFollowStatusBadgeUpdateAfterDelay:(NSTimeInterval)delay;
- (UIView *)bht_findProfileRootView;
@end

@interface AWESettingItemModel: NSObject
@property(nonatomic, copy, readwrite) NSString *identifier;
@property(nonatomic, copy, readwrite) NSString *title;
@property(nonatomic, copy, readwrite) NSString *detail;
@property(nonatomic, strong, readwrite) UIImage *iconImage;
@property(nonatomic, assign, readwrite) NSUInteger type;
- (instancetype)initWithIdentifier:(NSString *)identifier;
@end

@interface TTKSettingsBaseCellPlugin: NSObject
@property(nonatomic, weak, readwrite) id context;
@property(nonatomic, strong, readwrite) AWESettingItemModel *itemModel;
- (instancetype)initWithPluginContext:(id)context;
@end

@interface AWEBaseListSectionViewModel: NSObject
@property(nonatomic, copy, readwrite) NSArray *modelsArray;
- (void)insertModel:(id)model atIndex:(NSInteger)index animated:(bool)animated;
@end

@interface AWESettingsNormalSectionViewModel: AWEBaseListSectionViewModel
@property(nonatomic, weak, readwrite) id context;
@property(nonatomic, copy, readwrite) NSString *sectionHeaderTitle;
@property(nonatomic, copy, readwrite) NSString *sectionIdentifier;
@property (nonatomic, strong) TTKSettingsBaseCellPlugin *bhtiktokCell; // tweak: cached settings row cell
@end

@interface AWEBaseListViewModel: NSObject
- (NSArray *)sectionViewModelsArray;
@end

@interface AWEPluginBaseViewModel: AWEBaseListViewModel
@end

@interface AWESettingsBaseViewModel: AWEPluginBaseViewModel
@end

@interface TTKSettingsViewModel: AWESettingsBaseViewModel
@end

@interface TTKSettingsBaseViewController: UIViewController
- (UITableView *)tableView;
@end

@interface AWESettingBaseViewController: UIViewController
- (UITableView *)tableView;
@end

@interface TTKLanguageViewController: UIViewController
@end

@interface AWEChooseLanguageViewController: UIViewController
@end

@interface TTKCommentTranslationConfig: NSObject
- (BOOL)isCommentAutoTranslationEnabled;
@end

@interface AWECommentsTranslationController: NSObject
@end

// 46.5.0: TIKTOKProfileHeaderView/Controller were removed by TikTok; the profile header
// is now built by the TTKProfileHeaderAdaptor / TTKProfileHeaderViewComponent family.
// Copy-profile-info long-press lives on TTKProfileRootView instead (see Tweak.x).
@interface TTKProfileHeaderAdaptorView: UIView
@end

@interface AWEProfileImagePreviewView: UIView
@property(strong, nonatomic, readwrite) UIImageView *avatar;
- (void)addHandleLongPress;
- (void)handleLongPress:(UILongPressGestureRecognizer *)sender;
@end

@interface AWEAwemeBaseViewController: UIViewController
@property(nonatomic, strong, readwrite) AWEAwemeModel *model;
@property (nonatomic, copy, readwrite) NSString *referString;
@property (nonatomic) id interactionController;
@property (nonatomic, assign) double defaultSeekToTime;
- (void)setDefaultSeekToTime:(double)time;
- (double)defaultSeekToTime;
- (double)currentPlaybackTime;
- (id)videoController;
- (void)play;
- (void)pause;
- (void)stop;
- (void)containerWillDisplay;
- (void)containerDidFullyDisplayWithReason:(NSInteger)arg1;
- (void)containerDidEndDisplaying;
- (void)prepareForDisplay;
- (void)configureWithModel:(id)model;
- (void)playerWillLoopPlaying:(id)arg1;
- (void)setPureMode:(BOOL)pure animated:(BOOL)animated;
- (void)setPureMode:(BOOL)pure animation:(BOOL)animation;
@end


@interface TTKFeedInteractionContainerElement: NSObject
- (void)hideAllElements:(BOOL)hide exceptArray:(id)array;
- (void)setPureMode:(BOOL)pure animateDuration:(double)duration;
@end

@interface TTKFeedInteractionMainContainerElement: TTKFeedInteractionContainerElement
@end

@interface TTKFeedInteractionLegacyMainContainerElement: TTKFeedInteractionMainContainerElement
@end

@interface AWEPlayPhotoAlbumViewController: UIViewController
@property(nonatomic, strong, readwrite) AWEAwemeModel *model;
- (NSIndexPath *)currentIndexPath;
@end

@interface TTKPhotoAlbumFeedCellController: AWEAwemeBaseViewController
{
    AWEPlayPhotoAlbumViewController *_photoAlbumController;
}
@end

@interface TTKPhotoAlbumDetailCellController: AWEAwemeBaseViewController
{
    AWEPlayPhotoAlbumViewController *_photoAlbumController;
}
@end

@interface AWEFeedCellViewController: AWEAwemeBaseViewController;
@property (nonatomic, strong, readwrite) AWEAwemeModel *model;
- (NSInteger)indexPath;
- (void)playerDidReadyForDisplay:(id)arg1;
- (void)playerWillLoopPlaying:(id)arg1;
@end

@interface AWEAwemeDetailCellViewController: AWEAwemeBaseViewController
@end

@interface TTKStoryContainerViewController: UIViewController
@property(nonatomic, strong, readwrite) AWEAwemeModel *model;
@property (nonatomic) id interactionController;
@end
@interface TTKStoryDetailContainerViewController: TTKStoryContainerViewController
@end


@interface AWEFeedViewTemplateCell: UITableViewCell
@property(nonatomic, strong, readwrite) UIViewController *viewController;
@property(nonatomic, strong, readwrite) UIViewController *parentVC;
@property(nonatomic, assign) BOOL elementsHidden;
@property (nonatomic, strong) JGProgressHUD *hud;
@property (nonatomic, retain) NSString *fileextension;
@property (nonatomic, retain) UIProgressView *progressView;
- (void)addHandleLongPress;
- (void)handleLongPress:(UILongPressGestureRecognizer *)sender;
- (void)addHideElementButton;
- (void)hideElementButtonHandler:(UIButton *)sender;
- (void)addDownloadButton;
- (void) downloadButtonHandler:(UIButton *)sender;
- (void)downloadVideo:(AWEAwemeBaseViewController *)rootVC;
- (void)downloadMusic:(AWEAwemeBaseViewController *)rootVC;
- (void)copyMusic:(AWEAwemeBaseViewController *)rootVC;
- (void)copyVideo:(AWEAwemeBaseViewController *)rootVC;
- (void)downloadHDVideo:(AWEAwemeBaseViewController *)rootVC;
- (void)downloadCoverImage:(AWEAwemeBaseViewController *)rootVC;
- (void)copyDecription:(AWEAwemeBaseViewController *)rootVC;
- (void)downloadPhotos:(TTKPhotoAlbumDetailCellController *)rootVC photoIndex:(unsigned long)index;
- (void)downloadPhotos:(TTKPhotoAlbumDetailCellController *)rootVC;
- (void)tapDownloadVideo;
- (void)addBHTikTokMenuButton;
- (void)bhtMenuButtonHandler:(UIButton *)sender;
- (void)setupBHTikTokMenu:(UIButton *)sender;
- (UIView *)bhtFindAvatarView:(UIView *)parent;
- (void)showBHTikTokDownloadActionSheet;
- (void)toggleBHTikTokHideElements;
- (void)applyClearDisplayMode:(BOOL)clear;
@end
@interface AWEFeedViewTemplateCell () <BHDownloadDelegate, BHMultipleDownloadDelegate>
@end

@interface AWEFeedViewCell: AWEFeedViewTemplateCell
@end

@interface AWEAwemeDetailTableViewCell: UITableViewCell
@property(nonatomic, strong, readwrite) UIViewController *viewController;
@property(nonatomic, strong, readwrite) UIViewController *parentVC;
@property(nonatomic, assign) BOOL elementsHidden;
@property (nonatomic, strong) JGProgressHUD *hud;
@property (nonatomic, retain) NSString *fileextension;
@property (nonatomic, retain) UIProgressView *progressView;
- (void)addHandleLongPress;
- (void)handleLongPress:(UILongPressGestureRecognizer *)sender;
- (void)addHideElementButton;
- (void)hideElementButtonHandler:(UIButton *)sender;
- (void)addDownloadButton;
- (void) downloadButtonHandler:(UIButton *)sender;
- (void)downloadVideo:(AWEAwemeBaseViewController *)rootVC;
- (void)downloadHDVideo:(AWEAwemeBaseViewController *)rootVC;
- (void)downloadCoverImage:(AWEAwemeBaseViewController *)rootVC;
- (void)downloadMusic:(AWEAwemeBaseViewController *)rootVC;
- (void)copyMusic:(AWEAwemeBaseViewController *)rootVC;
- (void)copyVideo:(AWEAwemeBaseViewController *)rootVC;
- (void)copyDecription:(AWEAwemeBaseViewController *)rootVC;
- (void)addBHTikTokMenuButton;
- (void)bhtMenuButtonHandler:(UIButton *)sender;
- (void)setupBHTikTokMenu:(UIButton *)sender;
- (UIView *)bhtFindAvatarView:(UIView *)parent;
- (void)showBHTikTokDownloadActionSheet;
- (void)toggleBHTikTokHideElements;
- (void)downloadPhotos:(TTKPhotoAlbumDetailCellController *)rootVC photoIndex:(unsigned long)index;
- (void)downloadPhotos:(TTKPhotoAlbumDetailCellController *)rootVC;
@end
@interface AWEAwemeDetailTableViewCell () <BHDownloadDelegate, BHMultipleDownloadDelegate>
@end

@interface TTKStoryDetailTableViewCell: UITableViewCell
@property(nonatomic, strong, readwrite) UIViewController *viewController;
@property(nonatomic, strong, readwrite) UIViewController *parentVC;
@property(nonatomic, assign) BOOL elementsHidden;
@property (nonatomic, strong) JGProgressHUD *hud;
@property (nonatomic, retain) NSString *fileextension;
- (void)addHideElementButton;
- (void)hideElementButtonHandler:(UIButton *)sender;
- (void)addDownloadButton;
- (void) downloadButtonHandler:(UIButton *)sender;
- (void)downloadVideo:(AWEAwemeBaseViewController *)rootVC;
- (void)downloadMusic:(AWEAwemeBaseViewController *)rootVC;
- (void)copyMusic:(AWEAwemeBaseViewController *)rootVC;
- (void)copyVideo:(AWEAwemeBaseViewController *)rootVC;
- (void)copyDecription:(AWEAwemeBaseViewController *)rootVC;
- (void)addBHTikTokMenuButton;
- (void)bhtMenuButtonHandler:(UIButton *)sender;
- (void)setupBHTikTokMenu:(UIButton *)sender;
- (UIView *)bhtFindAvatarView:(UIView *)parent;
- (void)showBHTikTokDownloadActionSheet;
- (void)toggleBHTikTokHideElements;
- (void)downloadPhotos:(TTKPhotoAlbumDetailCellController *)rootVC photoIndex:(unsigned long)index;
- (void)downloadPhotos:(TTKPhotoAlbumDetailCellController *)rootVC;
@end
@interface BHTStoryProgressBar : UIView
@property (nonatomic, strong) UIView *trackBgView;
@property (nonatomic, strong) UIView *trackFillView;
@property (nonatomic, strong) UIView *thumbView;
@property (nonatomic, assign) BOOL isDragging;
@property (nonatomic, assign) CGFloat progress;
@property (nonatomic, strong) NSTimer *timer;
@property (nonatomic, weak) id cell;
- (void)startTimer;
- (void)stopTimer;
- (void)updateProgress:(CGFloat)p;
- (void)seekToPercent:(CGFloat)percent;
@end

@interface TTKStory2FeedViewController : UIViewController
@end

@interface TTKStory2ViewerViewController : UIViewController
@end

@interface TTKStoryDetailTableViewCell () <BHDownloadDelegate, BHMultipleDownloadDelegate>
@property (nonatomic, strong) id bht_storyModel;
@property (nonatomic, strong) BHTStoryProgressBar *bht_progressBar;
- (void)configWithModel:(id)model;
- (void)configureWithModel:(id)model;
- (void)bht_updateProgressBarState;
- (void)bht_layoutProgressBar;
- (id)bht_findPlayer;
- (NSNumber *)bht_storyCurrentPlaybackPercent;
- (void)bht_seekStoryToPercent:(NSNumber *)percentNum;
- (void)downloadCoverImage:(AWEAwemeBaseViewController *)rootVC;
- (void)applyClearDisplayMode:(BOOL)clear;
@end

@interface TTKFeedPassthroughStackView: UIStackView
@end

@interface TUXActionSheetAction: NSObject
@property(nonatomic) NSString *title;
@property(nonatomic) NSString *subtitle;
@property(nonatomic) NSString *imageLabel;
@property(nonatomic) UIImage *image;
+ (instancetype)actionWithStyle:(NSUInteger)style title:(NSString *)title subtitle:(NSString *)subtitle image:(UIImage *)image imageLabel:(NSString *)imageLabel handler:(void (^ __nullable)(TUXActionSheetAction *action))handler;
+ (instancetype)actionWithStyle:(NSUInteger)style title:(NSString *)title subtitle:(NSString *)subtitle image:(UIImage *)image handler:(void (^ __nullable)(TUXActionSheetAction *action))handler;
+ (instancetype)actionWithStyle:(NSUInteger)style title:(NSString *)title handler:(void (^ __nullable)(TUXActionSheetAction *action))handler;
- (instancetype)initWithStyle:(NSUInteger)style title:(NSString *)title subtitle:(NSString *)subtitle image:(UIImage *)image imageLabel:(NSString *)imageLabel handler:(void (^ __nullable)(TUXActionSheetAction *action))handler;
@end

@interface TUXActionSheetController: UIViewController
@property(nonatomic, assign, readwrite) BOOL dismissOnDraggingDown;
@property(nonatomic, strong, readwrite) UITableView *tableView;
@property(nonatomic, readonly) NSArray<TUXActionSheetAction *> *actions;
- (instancetype)initWithTitle:(NSString *)title;
- (void)addAction:(TUXActionSheetAction *)action;
@end

@interface TTKCommentListRowActionContext: NSObject
@property (nonatomic, strong) id comment;
@property (nonatomic, strong) id commentModel;
@property (nonatomic, strong) id cell;
@property (nonatomic, strong) NSIndexPath *indexPath;
@end

@interface TTKCommentListRowActionHandler: NSObject
@property (nonatomic, strong) TTKCommentListRowActionContext *context;
@property (nonatomic, strong) id selectedComment;
- (void)showActionSheetController:(TUXActionSheetController *)controller;
- (void)showActionSheetAtIndexPath:(id)indexPath;
@end

@interface AWEPlayInteractionLikeElement : NSObject
- (void)buttonClicked;
@end

@interface AWEUIAlertView: UIView
+ (void)showAlertWithTitle:(NSString *)title description:(NSString *)description image:(UIImage *)image actionButtonTitle:(NSString *)actionButtonTitle cancelButtonTitle:(NSString *)cancelButtonTitle actionBlock:(void (^)(void))actionBlock cancelBlock:(void (^)(void))cancelBlock;
@end

@interface AWEToast: NSObject
+ (void)showSuccess:(NSString *)title;
+ (void)showError:(NSString *)title;
@end

@interface AWEPlayVideoPlayerController : NSObject
@property(nonatomic) AWEAwemeBaseViewController *container;
@property(nonatomic, strong) AWEAwemeModel *model;
- (AWEAwemeModel *)awemeModel;
- (void)setPlayerSeekTime:(double)arg1 completion:(id)arg2;
- (void)play;
- (void)pause;
- (void)stop;
- (void)reset;
- (void)containerDidEndDisplaying;
- (double)currentPlaybackTime;
- (double)totalDuration;
- (void)seekToTime:(double)time completion:(void(^)(BOOL))completion;
- (void)seekToTime:(double)time completion:(id)completion renderCompletion:(id)renderCompletion;
- (void)seekToPercent:(double)percent completeBlock:(void(^)(BOOL))block;
- (void)updatePlayerIfNeeded;
- (void)setSpeed:(CGFloat)speed;
@end

@interface NSObject (BHTikTokPlayerSeeking)
- (void)seekToTime:(double)time completion:(id)completion renderCompletion:(id)renderCompletion;
@end

@interface TTKSearchEntranceButton: UIButton
@end

@interface AWEPlayInteractionWarningElementView: UIView
- (id)warningImage;
- (id)warningLabel;
@end
@interface AWEFeedContainerViewController: UIViewController
@property(nonatomic, strong, readwrite) TTKSearchEntranceButton *searchEntranceView;
@end

@interface AWENewFeedTableViewController : UIViewController
@property(nonatomic, weak, readwrite) UIViewController *tabContainerController;
@property (nonatomic, assign, readonly) AWEAwemeModel *currentAweme;
- (void)scrollToNextVideo;
- (void)pause;
- (void)stop;
@end

@interface TTKProfileBaseComponentModel : NSObject
@property (nonatomic, strong) NSString *componentID;
@property (nonatomic, copy, readwrite) NSString *name;
@property (nonatomic, copy, readwrite) NSArray *components;
@property (nonatomic, copy, readwrite) NSDictionary *bizData;
- (NSString *)formattedStringFromNumber:(NSNumber *)number; //new 
- (NSNumber *)numberFromUserDefaultsForKey:(NSString *)key; // new
@end

// TikTok's central config for the Offline Videos feature (verified in MusicallyCore 46.5.0 ObjC metadata)
@interface AWEOfflineVideoConfigUtils : NSObject
+ (NSInteger)shouldDownloadCount;
+ (NSInteger)defaultShouldDownloadCount;
+ (int)getFinalCountWithCount:(int)count;
+ (BOOL)isAtMaxDownloadCount;
@end

// Libra / A/B experiment stack (signatures verified in MusicallyCore 46.5.0 ObjC metadata)
@interface AWEABTestManager : NSObject
+ (instancetype)sharedManager;
+ (void)debugOverride_EnabledMock:(BOOL)enabled;
+ (void)debugOverride_SetMockValue:(id)value forKey:(id)key;
+ (void)debugOverride_RemoveMockValueForKey:(id)key;
+ (void)debugOverride_ClearAllMock;
- (id)getStableValueWithKey:(id)key;
- (id)getUidABTestValue:(id)key stable:(BOOL)stable defaultValue:(id)defaultValue;
- (id)stableValues;
- (id)currentActiveABTestData;
- (id)readABTestData;
@end

@interface TTKClientABTestService : NSObject
- (id)clientABValueFor:(id)key;
@end

@interface AWEShareContext : NSObject
@property (nonatomic, strong) AWEAwemeModel *aweme;
@property (nonatomic, strong) id model;
@end

@interface AWEShareBaseChannel : NSObject
- (instancetype)init;
- (id)context;
- (NSString *)shareType;
- (NSUInteger)shareCategory;
- (NSString *)shareTitle;
- (UIImage *)shareImage;
- (NSString *)shareImageIconName;
- (BOOL)isShareItemEnabled;
- (id)makeItemWithStyle:(NSUInteger)style inView:(UIView *)view;
- (BOOL)prepareWithContext:(id)context;
- (void)shareWithCompletion:(id)completion;
@end

@interface AWEDownloadShareChannel : AWEShareBaseChannel
@end

@interface TTKShareConfiguration : NSObject
- (id)initWithShareContext:(id)context;
@property (nonatomic, strong) id shareContext;
@end

@interface AWEShareItem : NSObject
- (instancetype)initWithType:(NSString *)type;
- (void)registerHandler:(void (^)(id item))handler forEvents:(NSUInteger)events;
@property (nonatomic, copy) NSString *shareType;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *sigTitle;
@property (nonatomic, strong) UIImage *image;
@property (nonatomic, copy) NSString *iconName;
@property (nonatomic, copy) NSString *iconColorName;
@property (nonatomic, copy) NSString *iconBackgroundColorName;
@property (nonatomic, copy) NSString *titleColorName;
@property (nonatomic, assign) BOOL enabled;
@property (nonatomic, assign) NSUInteger style;
@property (nonatomic, assign) NSUInteger longPressStyle;
@property (nonatomic, assign) NSUInteger shareCategory;
- (void)notifyDelegateWithEvents:(id)events;
@end

@interface TTKNSharePanelViewModel : NSObject
@property (nonatomic, copy) NSArray *actionRowItems;
@property (nonatomic, copy) NSArray *groupedActionItems;
@property (nonatomic, copy) NSArray *firstRowItems;
@property (nonatomic, copy) NSArray *secondRowItems;
@property (nonatomic, copy) NSArray *channelRowItems;
- (void)updateActionCell:(id)cell indexPath:(NSIndexPath *)indexPath;
@end

@interface TTKNShareRowView : UIView
- (void)setItemSelectHandler:(void (^)(id item))handler;
@end

@interface AWENShareRowView : UIView
- (void)setItemSelectHandler:(void (^)(id item))handler;
@end

@interface _UIConcretePasteboard : UIPasteboard
@end

@interface TTKFeedInteractionLongPressPanelManager : NSObject
- (void)longPressToggleStableClearMode;
@end

@interface TTKFeedExitClearModeElement : NSObject
- (void)exitButtonTapped;
@end

@interface TTKFeedDeeperCleanModeComponent : NSObject
- (void)respondCloseButtonClick:(id)sender;
- (void)p_exitDeeperCleanModeOnDisappearIfNeeded;
@end

@interface TTKFeedInteractionSurveyManager : NSObject
- (void)exitStableClearMode;
@end

@interface TTKFeedClearModeComponent : NSObject
- (void)containerViewDidDisappear;
- (void)_anotherPlayerAppeared:(id)arg1;
- (void)p_resetUnstableClearModeIfNeeded;
@end

@interface TTKFeedDetailClearModeComponent : NSObject
- (void)containerViewDidDisappear;
- (void)_anotherPlayerAppeared:(id)arg1;
- (void)p_resetUnstableClearModeIfNeeded;
@end

@interface TTKFeedInteractionClearModeManager : NSObject
- (void)containerDidEndDisplaying;
@end

@interface NSObject (TweakiTokClearModeSelectors)
- (void)setPureMode:(BOOL)pure animateDuration:(double)duration;
- (void)setPureMode:(BOOL)pure animated:(BOOL)animated;
- (void)setPureMode:(BOOL)pure animation:(BOOL)animation;
- (void)applyClearDisplayMode:(BOOL)clear;
@end

@interface _TtC17TikTokCommentImpl37TTKCommentSimplifiedLongPressMenuView : UIView
- (void)bht_downloadStickerAction;
@end

@interface _TtC17TikTokCommentImplP33_C1E0E7481200C725CEE222241A9497CE10RowControl : UIControl
@end

@interface TTKCommentSimplifiedLongPressViewController : UIViewController
@end

@interface _TtC17TikTokCommentImpl31CommentLongPressPanelActionCell : UIView
@end

@interface _TtC17TikTokCommentImpl34CommentCellLongPressViewController : UIViewController
- (void)bht_onPanelFullRowDownloadTapped;
@end

@interface TTKCommentCellLongPressViewController : UIViewController
- (void)bht_onPanelFullRowDownloadTapped;
@end

@interface _TtC17TikTokCommentImpl19TTKCommentMediaView : UIView
@end

@interface _TtC17TikTokIMImplSwift34IMStickerDetailPanelViewController : UIViewController
@end

@interface _TtC17TikTokIMImplSwift40IMStickerDetailPanelActionViewController : UIViewController
@end

static BOOL is_iPad() {
    if ([(NSString *)[UIDevice currentDevice].model hasPrefix:@"iPad"]) {
        return YES;
    }
    return NO;
}

static UIViewController * _Nullable _topMostController(UIViewController * _Nonnull cont) {
    UIViewController *topController = cont;
    while (topController.presentedViewController) {
        topController = topController.presentedViewController;
    }
    if ([topController isKindOfClass:[UINavigationController class]]) {
        UIViewController *visible = ((UINavigationController *)topController).visibleViewController;
        if (visible) {
            topController = visible;
        }
    }
    return (topController != cont ? topController : nil);
}
static UIViewController * _Nonnull topMostController() {
    UIViewController *topController = [UIApplication sharedApplication].keyWindow.rootViewController;
    UIViewController *next = nil;
    while ((next = _topMostController(topController)) != nil) {
        topController = next;
    }
    return topController;
}
