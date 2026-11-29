#import "TikTokHeaders.h"
#import "CrashLogger.h"
#import <objc/runtime.h>
#import <objc/message.h>

NSArray *jailbreakPaths;

static __weak id sCurrentActiveCell = nil;
static __weak AWEAwemeBaseViewController *sCurrentActiveAwemeBaseVC = nil;
static __weak AWEPlayVideoPlayerController *sCurrentActivePlayerController = nil;
static __weak TTVideoEngine *sCurrentActiveVideoEngine = nil;
static __weak AWEAwemeModel *sCurrentShareAweme = nil;
static __weak TTKStoryDetailTableViewCell *sCurrentActiveStoryCell = nil;
static NSMutableDictionary<NSString *, NSNumber *> *sSavedPlaybackPositions = nil;
static NSString *sCurrentActiveAwemeItemID = nil;
static BOOL sDidResumeCurrentItem = NO;
static uint64_t sResumeSeq = 0;
static dispatch_source_t sPlaybackPollTimer = nil;
static NSMutableSet<NSString *> *sAutoTranslatedCommentIDs = nil;

static NSString *bht_getAwemeItemID(AWEAwemeBaseViewController *vc);
static void bht_savePlaybackPosition(NSString *itemID, double curr, double total);
static void bht_recordCurrentPlaybackPosition(double time, double duration);
static void bht_savePlaybackPositionFromVC(AWEAwemeBaseViewController *vc);
static void bht_performSingleSeek(AWEAwemeBaseViewController *vc, TTVideoEngine *engine, double targetTime);
static void bht_prepareDefaultSeekTimeForVC(AWEAwemeBaseViewController *vc);
static void bht_applyResumePlaybackToVC(AWEAwemeBaseViewController *vc);
static void bht_onActiveVideoChanged(AWEAwemeBaseViewController *newVC);
static void bht_startPlaybackTracker(TTVideoEngine *engine);
static void bht_stopPlaybackTracker(void);

static NSString *bht_emojiForCountryCode(NSString *countryCode) {
    if (!countryCode || ![countryCode isKindOfClass:[NSString class]] || countryCode.length != 2) {
        return nil;
    }
    NSString *uppercaseCountryCode = [countryCode uppercaseString];
    uint32_t firstLetter = [uppercaseCountryCode characterAtIndex:0] + 0x1F1E6 - 'A';
    uint32_t secondLetter = [uppercaseCountryCode characterAtIndex:1] + 0x1F1E6 - 'A';
    NSString *flagEmoji = [[NSString alloc] initWithBytes:&firstLetter length:4 encoding:NSUTF32LittleEndianStringEncoding];
    flagEmoji = [flagEmoji stringByAppendingString:[[NSString alloc] initWithBytes:&secondLetter length:4 encoding:NSUTF32LittleEndianStringEncoding]];
    return flagEmoji;
}

static AWEAwemeModel *bht_getAwemeModelFromView(UIView *view) {
    if (view) {
        UIResponder *r = view;
        int depth = 0;
        while (r && depth++ < 25) {
            if ([r respondsToSelector:@selector(model)]) {
                #pragma clang diagnostic push
                #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
                id m = [r performSelector:@selector(model)];
                #pragma clang diagnostic pop
                if ([m isKindOfClass:%c(AWEAwemeModel)]) {
                    return (AWEAwemeModel *)m;
                }
            }
            if ([r respondsToSelector:@selector(awemeModel)]) {
                #pragma clang diagnostic push
                #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
                id m = [r performSelector:@selector(awemeModel)];
                #pragma clang diagnostic pop
                if ([m isKindOfClass:%c(AWEAwemeModel)]) {
                    return (AWEAwemeModel *)m;
                }
            }
            if ([r respondsToSelector:@selector(context)]) {
                #pragma clang diagnostic push
                #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
                id ctx = [r performSelector:@selector(context)];
                #pragma clang diagnostic pop
                if (ctx && [ctx respondsToSelector:@selector(model)]) {
                    id m = [ctx performSelector:@selector(model)];
                    if ([m isKindOfClass:%c(AWEAwemeModel)]) {
                        return (AWEAwemeModel *)m;
                    }
                }
            }
            r = [r nextResponder];
        }
    }
    if (sCurrentActiveCell && [sCurrentActiveCell respondsToSelector:@selector(model)]) {
        id m = [sCurrentActiveCell performSelector:@selector(model)];
        if ([m isKindOfClass:%c(AWEAwemeModel)]) {
            return (AWEAwemeModel *)m;
        }
    }
    if (sCurrentActiveAwemeBaseVC && [sCurrentActiveAwemeBaseVC respondsToSelector:@selector(model)]) {
        return sCurrentActiveAwemeBaseVC.model;
    }
    return nil;
}

static void bht_refreshAuthorLabelInCell(UIView *cellView) {
    if (!cellView) return;
    if (![BHIManager alwaysShowPublishDate] && ![BHIManager uploadRegion] && ![BHIManager showUsername]) {
        return;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        NSMutableArray *queue = [NSMutableArray arrayWithObject:cellView];
        int count = 0;
        while (queue.count > 0 && count++ < 100) {
            UIView *v = queue.firstObject;
            [queue removeObjectAtIndex:0];
            if ([v isKindOfClass:%c(AWEPlayInteractionAuthorUserNameButton)]) {
                for (UIView *sub in v.subviews) {
                    if ([sub isKindOfClass:%c(TUXLabel)]) {
                        TUXLabel *lbl = (TUXLabel *)sub;
                        NSString *curr = lbl.text;
                        if (curr.length > 0) {
                            [lbl setText:curr];
                        }
                    }
                }
                break;
            }
            [queue addObjectsFromArray:v.subviews];
        }
    });
}

@implementation BHTMenuButton
- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:NO];
}
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    CGRect touchBounds = CGRectInset(self.bounds, -12, -12);
    return CGRectContainsPoint(touchBounds, point);
}
- (UITargetedPreview *)contextMenuInteraction:(UIContextMenuInteraction *)interaction previewForHighlightingMenuWithConfiguration:(UIContextMenuConfiguration *)configuration {
    UIPreviewParameters *params = [[UIPreviewParameters alloc] init];
    params.backgroundColor = [UIColor clearColor];
    params.shadowPath = [UIBezierPath bezierPath];
    params.visiblePath = [UIBezierPath bezierPathWithOvalInRect:self.bounds];
    return [[UITargetedPreview alloc] initWithView:self parameters:params];
}
- (UITargetedPreview *)contextMenuInteraction:(UIContextMenuInteraction *)interaction previewForDismissingMenuWithConfiguration:(UIContextMenuConfiguration *)configuration {
    UIPreviewParameters *params = [[UIPreviewParameters alloc] init];
    params.backgroundColor = [UIColor clearColor];
    params.shadowPath = [UIBezierPath bezierPath];
    params.visiblePath = [UIBezierPath bezierPathWithOvalInRect:self.bounds];
    return [[UITargetedPreview alloc] initWithView:self parameters:params];
}
@end

@interface BHTRefreshRateManager : NSObject
@property (nonatomic, strong) CADisplayLink *displayLink;
+ (instancetype)sharedManager;
- (void)updateRefreshRate;
- (void)handleAppDidBecomeActive;
- (void)handleAppDidEnterBackground;
@end

@implementation BHTRefreshRateManager
+ (instancetype)sharedManager {
    static BHTRefreshRateManager *sManager = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sManager = [[BHTRefreshRateManager alloc] init];
    });
    return sManager;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(handleAppDidBecomeActive)
                                                     name:UIApplicationDidBecomeActiveNotification
                                                   object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(handleAppDidEnterBackground)
                                                     name:UIApplicationDidEnterBackgroundNotification
                                                   object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(updateRefreshRate)
                                                     name:@"TweakiTokRefreshRateDidChangeNotification"
                                                   object:nil];
    }
    return self;
}

- (void)onDisplayTick:(CADisplayLink *)link {
    // Empty tick method: continuous active CADisplayLink scheduled in NSRunLoopCommonModes
    // forces QuartzCore WindowServer compositor to lock at maximum refresh rate (120 Hz).
}

- (void)updateRefreshRate {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (![BHIManager keepRefreshRate]) {
            if (self.displayLink) {
                [self.displayLink invalidate];
                self.displayLink = nil;
            }
            return;
        }

        NSInteger maxFps = [UIScreen mainScreen].maximumFramesPerSecond;
        if (maxFps < 60) {
            maxFps = 60;
        }

        if (!self.displayLink) {
            self.displayLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(onDisplayTick:)];
            if (@available(iOS 15.0, *)) {
                self.displayLink.preferredFrameRateRange = CAFrameRateRangeMake((float)maxFps, (float)maxFps, (float)maxFps);
            } else {
                self.displayLink.preferredFramesPerSecond = maxFps;
            }
            [self.displayLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
        } else {
            self.displayLink.paused = NO;
            if (@available(iOS 15.0, *)) {
                self.displayLink.preferredFrameRateRange = CAFrameRateRangeMake((float)maxFps, (float)maxFps, (float)maxFps);
            } else {
                self.displayLink.preferredFramesPerSecond = maxFps;
            }
        }
    });
}

- (void)handleAppDidBecomeActive {
    [self updateRefreshRate];
}

- (void)handleAppDidEnterBackground {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.displayLink) {
            self.displayLink.paused = YES;
        }
    });
}
@end



%hook TTKFeedInteractionContainerElement
- (void)hideAllElements:(BOOL)hide exceptArray:(id)array {
    %orig;
    if (sCurrentActiveCell) {
        @try {
            if ([sCurrentActiveCell respondsToSelector:@selector(setElementsHidden:)]) {
                ((AWEFeedViewTemplateCell *)sCurrentActiveCell).elementsHidden = hide;
            }
        } @catch (__unused NSException *e) {}
        UIView *btn = [((UIView *)sCurrentActiveCell) viewWithTag:997];
        if (btn) {
            btn.hidden = hide;
            btn.alpha = hide ? 0.0 : 1.0;
        }
    }
}
%end




static void showConfirmation(void (^okHandler)(void)) {
  NSString *title = [BHIManager localizedString:@"TweakiTok, Hi" tr:@"TweakiTok, Selam"];
  NSString *desc = [BHIManager localizedString:@"Are you sure?" tr:@"Emin misiniz?"];
  NSString *yes = [BHIManager localizedString:@"Yes" tr:@"Evet"];
  NSString *no = [BHIManager localizedString:@"No" tr:@"Hayır"];
  [%c(AWEUIAlertView) showAlertWithTitle:title description:desc image:nil actionButtonTitle:yes cancelButtonTitle:no actionBlock:^{
    okHandler();
  } cancelBlock:nil];
}

static BOOL sIsConfirmingLike = NO;
static BOOL sIsClearDisplayActive = NO;
static BOOL sIsHandlingClearDisplay = NO;

static void showLikeConfirmation(void (^okHandler)(void)) {
  NSString *title = [BHIManager localizedString:@"TweakiTok, Hi" tr:@"TweakiTok, Selam"];
  NSString *desc = [BHIManager localizedString:@"Do you want to like this video?" tr:@"Bu videoyu beğenmek istiyor musunuz?"];
  NSString *yes = [BHIManager localizedString:@"Yes" tr:@"Evet"];
  NSString *no = [BHIManager localizedString:@"No" tr:@"Hayır"];
  sIsConfirmingLike = YES;
  [%c(AWEUIAlertView) showAlertWithTitle:title description:desc image:nil actionButtonTitle:yes cancelButtonTitle:no actionBlock:^{
    if (okHandler) {
      okHandler();
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
      sIsConfirmingLike = NO;
    });
  } cancelBlock:^{
    sIsConfirmingLike = NO;
  }];
}

%hook AppDelegate
- (_Bool)application:(UIApplication *)application didFinishLaunchingWithOptions:(id)arg2 {
    %orig;
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"flex_enebaled"]) {
        [[%c(FLEXManager) performSelector:@selector(sharedManager)] performSelector:@selector(showExplorer)];
    }
    if (![[NSUserDefaults standardUserDefaults] objectForKey:@"BHTikTokFirstRun"]) {
        [[NSUserDefaults standardUserDefaults] setValue:@"BHTikTokFirstRun" forKey:@"BHTikTokFirstRun"];
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"hide_ads"];
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"download_button"];
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"download_story"];
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"live_record_button"];
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"remove_elements_button"];
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"show_porgress_bar"];
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"save_profile"];
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"copy_profile_information"];
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"download_cover_image"];
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"follow_status_badge"];
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"extended_bio"];
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"extendedComment"];
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"sanitize_links"];
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"disable_screenshot_detection"];
        [[NSUserDefaults standardUserDefaults] setBool:false forKey:@"disable_telemetry"];
        [[NSUserDefaults standardUserDefaults] setBool:false forKey:@"always_show_publish_date"];
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"copy_comment_without_username"];
        [[NSUserDefaults standardUserDefaults] setBool:false forKey:@"remember_clear_display"];
        [[NSUserDefaults standardUserDefaults] setBool:false forKey:@"resume_video_playback"];
        [[NSUserDefaults standardUserDefaults] setBool:false forKey:@"keep_refresh_rate"];
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"auto_translate_comments"];
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"download_comment_stickers"];
        [BHIManager syncWithTikTokLanguageIfNeeded];
    }
    if (![[NSUserDefaults standardUserDefaults] objectForKey:@"remove_elements_button"]) {
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"remove_elements_button"];
    }
    if (![[NSUserDefaults standardUserDefaults] objectForKey:@"sanitize_links"]) {
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"sanitize_links"];
    }
    if (![[NSUserDefaults standardUserDefaults] objectForKey:@"disable_screenshot_detection"]) {
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"disable_screenshot_detection"];
    }
    if (![[NSUserDefaults standardUserDefaults] objectForKey:@"disable_telemetry"]) {
        [[NSUserDefaults standardUserDefaults] setBool:false forKey:@"disable_telemetry"];
    }
    if (![[NSUserDefaults standardUserDefaults] objectForKey:@"always_show_publish_date"]) {
        [[NSUserDefaults standardUserDefaults] setBool:false forKey:@"always_show_publish_date"];
    }
    if (![[NSUserDefaults standardUserDefaults] objectForKey:@"copy_comment_without_username"]) {
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"copy_comment_without_username"];
    }
    if (![[NSUserDefaults standardUserDefaults] objectForKey:@"remember_clear_display"]) {
        [[NSUserDefaults standardUserDefaults] setBool:false forKey:@"remember_clear_display"];
    }
    if (![[NSUserDefaults standardUserDefaults] objectForKey:@"resume_video_playback"]) {
        [[NSUserDefaults standardUserDefaults] setBool:false forKey:@"resume_video_playback"];
    }
    if (![[NSUserDefaults standardUserDefaults] objectForKey:@"keep_refresh_rate"]) {
        [[NSUserDefaults standardUserDefaults] setBool:false forKey:@"keep_refresh_rate"];
    }
    if (![[NSUserDefaults standardUserDefaults] objectForKey:@"auto_translate_comments"]) {
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"auto_translate_comments"];
    }
    [BHIManager syncWithTikTokLanguageIfNeeded];
    if (![[NSUserDefaults standardUserDefaults] objectForKey:@"download_cover_image"]) {
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"download_cover_image"];
    }
    if (![[NSUserDefaults standardUserDefaults] objectForKey:@"follow_status_badge"]) {
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"follow_status_badge"];
    }
    if (![[NSUserDefaults standardUserDefaults] objectForKey:@"download_comment_stickers"]) {
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"download_comment_stickers"];
    }
    if (![[NSUserDefaults standardUserDefaults] objectForKey:@"BHTikTokV2ButtonsMigrated"]) {
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"BHTikTokV2ButtonsMigrated"];
        if (![[NSUserDefaults standardUserDefaults] objectForKey:@"download_story"]) {
            [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"download_story"];
        }
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"remove_elements_button"];
        if (![[NSUserDefaults standardUserDefaults] objectForKey:@"download_button"]) {
            [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"download_button"];
        [[NSUserDefaults standardUserDefaults] setBool:true forKey:@"download_story"];
        }
    }
    // Labs: re-apply A/B overrides through TikTok's own debug-override mock layer
    // (AWEABTestManager debugOverride_* API, verified present in MusicallyCore 46.5.0).
    // The %hook backstops below cover readers that bypass the mock layer.
    NSDictionary *abOverrides = [BHIManager abOverrides];
    if (abOverrides.count > 0) {
        [%c(AWEABTestManager) debugOverride_EnabledMock:YES];
        for (NSString *abKey in abOverrides) {
            [%c(AWEABTestManager) debugOverride_SetMockValue:abOverrides[abKey] forKey:abKey];
        }
    }
    [BHIManager cleanCache];
    [[BHTRefreshRateManager sharedManager] updateRefreshRate];
    return true;
}

static BOOL isAuthenticationShowed = FALSE;
- (void)applicationDidBecomeActive:(id)arg1 { // old app lock TODO: add face-id
  %orig;
  TTK_RecordBreadcrumb("AppDelegate: applicationDidBecomeActive");
  [[BHTRefreshRateManager sharedManager] updateRefreshRate];

  if ([BHIManager appLock] && !isAuthenticationShowed) {
    UIViewController *rootController = [[self window] rootViewController];
    SecurityViewController *securityViewController = [SecurityViewController new];
    securityViewController.modalPresentationStyle = UIModalPresentationOverFullScreen;
    [rootController presentViewController:securityViewController animated:YES completion:nil];
    isAuthenticationShowed = TRUE;
  }
}

- (void)applicationWillEnterForeground:(id)arg1 {
  %orig;
  TTK_RecordBreadcrumb("AppDelegate: applicationWillEnterForeground");
  isAuthenticationShowed = FALSE;
}

- (void)applicationDidEnterBackground:(id)arg1 {
  %orig;
  TTK_RecordBreadcrumb("AppDelegate: applicationDidEnterBackground");
}

- (void)applicationWillTerminate:(id)arg1 {
  %orig;
  TTK_RecordBreadcrumb("AppDelegate: applicationWillTerminate");
  TTK_RecordCleanExit();
}
%end

%hook TTKMediaSpeedControlService
- (void)setPlaybackRate:(CGFloat)arg1 {
    NSNumber *speed = [BHIManager selectedSpeed];
    if (![BHIManager speedEnabled] || [speed isEqualToNumber:@1]) {
        return %orig;
    }
    if ([BHIManager speedEnabled]) {
        if ([BHIManager selectedSpeed]) {
            return %orig([speed floatValue]);
        }
    } else {
        return %orig;
    }
}
%end

%hook AWEUserWorkCollectionViewCell
- (void)configWithModel:(id)arg1 isMine:(BOOL)arg2 { // Video like count & upload date lables
    %orig;
    if ([BHIManager videoLikeCount] || [BHIManager videoUploadDate]) {
        for (int i = 0; i < [[self.contentView subviews] count]; i ++) {
            UIView *j = [[self.contentView subviews] objectAtIndex:i];
            if (j.tag == 1001) {
                [j removeFromSuperview];
            } 
            else if (j.tag == 1002) {
                [j removeFromSuperview];
            }
        }

        AWEAwemeModel *model = [self model];
        AWEAwemeStatisticsModel *statistics = [model statistics];
        NSNumber *createTime = [model createTime];
        NSNumber *likeCount = [statistics diggCount];
        NSString *likeCountFormatted = [self formattedNumber:[likeCount integerValue]];
        NSString *formattedDate = [self formattedDateStringFromTimestamp:[createTime doubleValue]];

        UILabel *likeCountLabel = [UILabel new];
        likeCountLabel.text = likeCountFormatted;
        likeCountLabel.textColor = [UIColor whiteColor];
        likeCountLabel.font = [UIFont boldSystemFontOfSize:13.0];
        likeCountLabel.tag = 1001;
        [likeCountLabel setTranslatesAutoresizingMaskIntoConstraints:false];
        
        UIImageView *heartImage = [UIImageView new];
        heartImage.image = [UIImage systemImageNamed:@"heart"];
        heartImage.tintColor = [UIColor whiteColor];
        [heartImage setTranslatesAutoresizingMaskIntoConstraints:false];

        UILabel *uploadDateLabel = [UILabel new];
        uploadDateLabel.text = formattedDate;
        uploadDateLabel.textColor = [UIColor whiteColor];
        uploadDateLabel.font = [UIFont boldSystemFontOfSize:13.0];
        uploadDateLabel.tag = 1002;
        [uploadDateLabel setTranslatesAutoresizingMaskIntoConstraints:false];

        UIImageView *clockImage = [UIImageView new];
        clockImage.image = [UIImage systemImageNamed:@"clock"];
        clockImage.tintColor = [UIColor whiteColor];
        [clockImage setTranslatesAutoresizingMaskIntoConstraints:false];
        

        for (int i = 0; i < [[self.contentView subviews] count]; i ++) {
            UIView *j = [[self.contentView subviews] objectAtIndex:i];
            if (j.tag == 1001) {
                [j removeFromSuperview];
            } 
            else if (j.tag == 1002) {
                [j removeFromSuperview];
            }
        }
        if ([BHIManager videoLikeCount]) {
        [self.contentView addSubview:heartImage];
        [NSLayoutConstraint activateConstraints:@[
                [heartImage.topAnchor constraintEqualToAnchor:self.safeAreaLayoutGuide.topAnchor constant:110],
                [heartImage.leadingAnchor constraintEqualToAnchor:self.safeAreaLayoutGuide.leadingAnchor constant:4],
                [heartImage.widthAnchor constraintEqualToConstant:16],
                [heartImage.heightAnchor constraintEqualToConstant:16],
            ]];
        [self.contentView addSubview:likeCountLabel];
        [NSLayoutConstraint activateConstraints:@[
                [likeCountLabel.topAnchor constraintEqualToAnchor:self.safeAreaLayoutGuide.topAnchor constant:109],
                [likeCountLabel.leadingAnchor constraintEqualToAnchor:self.safeAreaLayoutGuide.leadingAnchor constant:23],
                [likeCountLabel.widthAnchor constraintEqualToConstant:200],
                [likeCountLabel.heightAnchor constraintEqualToConstant:16],
            ]];
        }
        if ([BHIManager videoUploadDate]) {
        [self.contentView addSubview:clockImage];
        [NSLayoutConstraint activateConstraints:@[
                [clockImage.topAnchor constraintEqualToAnchor:self.safeAreaLayoutGuide.topAnchor constant:128],
                [clockImage.leadingAnchor constraintEqualToAnchor:self.safeAreaLayoutGuide.leadingAnchor constant:4],
                [clockImage.widthAnchor constraintEqualToConstant:16],
                [clockImage.heightAnchor constraintEqualToConstant:16],
            ]];
        [self.contentView addSubview:uploadDateLabel];
        [NSLayoutConstraint activateConstraints:@[
                [uploadDateLabel.topAnchor constraintEqualToAnchor:self.safeAreaLayoutGuide.topAnchor constant:127],
                [uploadDateLabel.leadingAnchor constraintEqualToAnchor:self.safeAreaLayoutGuide.leadingAnchor constant:23],
                [uploadDateLabel.widthAnchor constraintEqualToConstant:200],
                [uploadDateLabel.heightAnchor constraintEqualToConstant:16],
            ]];
        }
    }
}
%new - (NSString *)formattedNumber:(NSInteger)number {

    if (number >= 1000000) {
        return [NSString stringWithFormat:@"%.1fm", number / 1000000.0];
    } else if (number >= 1000) {
        return [NSString stringWithFormat:@"%.1fk", number / 1000.0];
    } else {
        return [NSString stringWithFormat:@"%ld", (long)number];
    }

}
%new - (NSString *)formattedDateStringFromTimestamp:(NSTimeInterval)timestamp {

    NSDate *date = [NSDate dateWithTimeIntervalSince1970:timestamp];
    NSDateFormatter *dateFormatter = [[NSDateFormatter alloc] init];
    dateFormatter.dateFormat = @"dd.MM.yy"; 
    return [dateFormatter stringFromDate:date];

}
%end

%hook TTKProfileRootView
- (void)layoutSubviews { // Video count & follow status badge
    %orig;
    if ([BHIManager profileVideoCount]) {
        id rootVC = [self yy_viewController];
        if (rootVC && [rootVC respondsToSelector:@selector(user)]) {
            AWEUserModel *user = [rootVC user];
            if (user && [user respondsToSelector:@selector(visibleVideosCount)]) {
                NSNumber *userVideoCount = [user visibleVideosCount];
                if (userVideoCount) {
                    UILabel *userVideoCountLabel = (UILabel *)[self viewWithTag:99824];
                    if (!userVideoCountLabel) {
                        userVideoCountLabel = [[UILabel alloc] initWithFrame:CGRectMake(0, 2, 100, 20.5)];
                        userVideoCountLabel.tag = 99824;
                        userVideoCountLabel.font = [UIFont systemFontOfSize:9.0];
                        [self addSubview:userVideoCountLabel];
                    }
                    userVideoCountLabel.text = [NSString stringWithFormat:@"Video Count: %@", userVideoCount];
                }
            }
        }
    }
    if ([BHIManager followStatusBadge]) {
        if (self.window) {
            [self bht_updateFollowStatusBadge];
        }
    } else {
        [self bht_removeFollowStatusBadge];
    }
}

%new - (void)bht_removeFollowStatusBadge {
    UIView *badge = [self viewWithTag:99823];
    if (badge) [badge removeFromSuperview];
}

%new - (void)bht_scheduleFollowStatusBadgeRetry {
    NSNumber *retries = objc_getAssociatedObject(self, @selector(bht_updateFollowStatusBadge));
    NSInteger count = retries ? [retries integerValue] : 0;
    if (count >= 12) return;
    objc_setAssociatedObject(self, @selector(bht_updateFollowStatusBadge), @(count + 1), OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || !strongSelf.window) return;
        [strongSelf bht_updateFollowStatusBadge];
    });
}

%new - (void)bht_updateFollowStatusBadge {
    if (!self.window) return;
    id rootVC = [self yy_viewController];
    if (!rootVC) return;

    // Detect if this is user's own profile - must ONLY show on other users' profiles:
    UIViewController *curr = (UIViewController *)rootVC;
    BOOL isOtherVC = NO;
    while (curr) {
        if ([curr isKindOfClass:NSClassFromString(@"TTKProfileOtherViewController")]) {
            isOtherVC = YES;
            break;
        }
        curr = curr.parentViewController;
    }
    if (!isOtherVC) {
        [self bht_removeFollowStatusBadge];
        return;
    }

    AWEUserModel *user = nil;
    @try {
        if ([rootVC respondsToSelector:@selector(user)]) {
            user = [rootVC user];
        }
        if (!user && [rootVC respondsToSelector:@selector(childViewControllers)]) {
            for (UIViewController *child in [rootVC childViewControllers]) {
                if ([child respondsToSelector:@selector(user)]) {
                    user = ((id (*)(id, SEL))objc_msgSend)(child, @selector(user));
                    if (user) break;
                }
            }
        }
        if (!user && [rootVC respondsToSelector:@selector(parentViewController)]) {
            UIViewController *parent = [rootVC parentViewController];
            if (parent && [parent respondsToSelector:@selector(user)]) {
                user = ((id (*)(id, SEL))objc_msgSend)(parent, @selector(user));
            }
        }
    } @catch (__unused NSException *e) {
        return;
    }

    if (!user) {
        // Data might still be loading from network; retry after a short delay
        [self bht_scheduleFollowStatusBadgeRetry];
        return;
    }

    if ([user respondsToSelector:@selector(isMe)] && [user isMe]) {
        [self bht_removeFollowStatusBadge];
        return;
    }
    if ([user respondsToSelector:@selector(isCurrentLoginUser)] && [user isCurrentLoginUser]) {
        [self bht_removeFollowStatusBadge];
        return;
    }

    BOOL followsYou = NO;
    if ([user respondsToSelector:@selector(followerStatus)]) {
        if ([user followerStatus] == 1) {
            followsYou = YES;
        }
    }
    if (!followsYou && [user respondsToSelector:@selector(followStatus)]) {
        if ([user followStatus] == 2) {
            followsYou = YES;
        }
    }

    NSString *handle = nil;
    if ([user respondsToSelector:@selector(uniqueID)] && [user uniqueID].length > 0) {
        handle = [user uniqueID];
    } else if ([user respondsToSelector:@selector(shortID)] && [user shortID].length > 0) {
        handle = [user shortID];
    } else if (user.socialName.length > 0) {
        handle = user.socialName;
    }
    if ([handle hasPrefix:@"@"]) {
        handle = [handle substringFromIndex:1];
    }

    UIView *usernameView = [self bht_findUsernameLabelWithHandle:handle];
    if (!usernameView) {
        [self bht_scheduleFollowStatusBadgeRetry];
        return;
    }
    objc_setAssociatedObject(self, @selector(bht_updateFollowStatusBadge), nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    UILabel *badge = (UILabel *)[self viewWithTag:99823];
    if (!badge) {
        badge = [[UILabel alloc] init];
        badge.tag = 99823;
        badge.font = [UIFont systemFontOfSize:11.0 weight:UIFontWeightSemibold];
        badge.textAlignment = NSTextAlignmentCenter;
        badge.layer.cornerRadius = 4.0;
        badge.layer.masksToBounds = YES;
        [self addSubview:badge];
    }

    BOOL tr = [BHIManager isTurkish];
    if (followsYou) {
        badge.text = tr ? @" Sizi takip ediyor " : @" Follows you ";
        badge.textColor = [UIColor colorWithRed:0.20 green:0.78 blue:0.35 alpha:1.0];
        badge.backgroundColor = [UIColor colorWithRed:0.20 green:0.78 blue:0.35 alpha:0.18];
    } else {
        badge.text = tr ? @" Sizi takip etmiyor " : @" Doesn't follow you ";
        badge.textColor = [UIColor colorWithRed:0.95 green:0.30 blue:0.30 alpha:1.0];
        badge.backgroundColor = [UIColor colorWithRed:0.95 green:0.30 blue:0.30 alpha:0.15];
    }

    [badge sizeToFit];
    CGFloat bw = badge.bounds.size.width + 10.0;
    CGFloat bh = 18.0;

    CGRect userRectInSelf = [self convertRect:usernameView.bounds fromView:usernameView];
    CGFloat textW = 0;
    NSString *uText = nil;
    UIFont *uFont = nil;
    if ([usernameView isKindOfClass:[UILabel class]]) {
        UILabel *ul = (UILabel *)usernameView;
        uText = ul.text ?: ul.attributedText.string;
        uFont = ul.font;
    }
    if (!uFont) uFont = [UIFont systemFontOfSize:14.0 weight:UIFontWeightRegular];
    if (uText.length > 0) {
        CGSize ts = [uText sizeWithAttributes:@{NSFontAttributeName: uFont}];
        textW = ts.width;
    }
    if (textW <= 0) {
        textW = [usernameView sizeThatFits:CGSizeMake(CGFLOAT_MAX, CGFLOAT_MAX)].width;
    }
    CGFloat actualW = MAX(MAX(userRectInSelf.size.width, textW), [usernameView sizeThatFits:CGSizeMake(CGFLOAT_MAX, CGFLOAT_MAX)].width);
    CGFloat bx = userRectInSelf.origin.x + actualW + 8.0;
    CGFloat by = userRectInSelf.origin.y + (userRectInSelf.size.height - bh) / 2.0;

    if (self.bounds.size.width > 0 && bx + bw > self.bounds.size.width - 10.0) {
        bx = self.bounds.size.width - bw - 10.0;
    }

    badge.frame = CGRectMake(bx, by, bw, bh);
    [self bringSubviewToFront:badge];
}

%new - (UIView *)bht_findUsernameLabelWithHandle:(NSString *)handle {
    if ([handle hasPrefix:@"@"]) {
        handle = [handle substringFromIndex:1];
    }
    NSString *handleWithAt = handle.length > 0 ? [NSString stringWithFormat:@"@%@", handle] : nil;

    NSMutableArray *queue = [NSMutableArray arrayWithObject:self];
    UIView *fallbackAtLabel = nil;

    while (queue.count > 0) {
        UIView *v = queue.firstObject;
        [queue removeObjectAtIndex:0];

        // The username handle is strictly in the top profile header (Y <= 260pt).
        // Any view below 260pt is follower counts, action buttons, or bio text!
        CGRect converted = [self convertRect:v.bounds fromView:v];
        if (converted.origin.y > 260.0) continue;

        // Skip bio / description views explicitly (TikTok uses TTTAttributedLabel for bio)
        NSString *clsName = NSStringFromClass([v class]);
        if ([clsName containsString:@"Bio"] || 
            [clsName containsString:@"Signature"] || 
            [clsName containsString:@"Description"] ||
            [clsName containsString:@"Work"] ||
            [v isKindOfClass:NSClassFromString(@"TTTAttributedLabel")]) {
            continue;
        }

        NSString *txt = nil;
        if ([v isKindOfClass:[UILabel class]]) {
            UILabel *ul = (UILabel *)v;
            // Username handles are always single-line labels
            if (ul.numberOfLines > 1) continue;
            txt = ul.text;
            if (!txt && ul.attributedText) {
                txt = ul.attributedText.string;
            }
        } else if ([v respondsToSelector:@selector(attributedText)]) {
            @try {
                id att = [v valueForKey:@"attributedText"];
                if ([att isKindOfClass:[NSAttributedString class]]) {
                    txt = [(NSAttributedString *)att string];
                }
            } @catch (__unused NSException *e) {}
        }
        if (!txt && [v respondsToSelector:@selector(text)]) {
            @try {
                id t = [v valueForKey:@"text"];
                if ([t isKindOfClass:[NSString class]]) txt = t;
            } @catch (__unused NSException *e) {}
        }

        if (txt.length > 0) {
            // Bios contain newlines; username handles NEVER have newlines
            if ([txt containsString:@"\n"] || [txt containsString:@"\r"]) {
                continue;
            }

            NSString *trimmed = [txt stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            
            // 1. Exact match with @handle (e.g. @cgsunar)
            if (handleWithAt && [trimmed isEqualToString:handleWithAt]) {
                return v;
            }
            // 2. Exact match with handle without @ (e.g. cgsunar)
            if (handle.length > 0 && [trimmed isEqualToString:handle]) {
                return v;
            }
            // 3. Starts with @handle and has no spaces/colons
            if (handleWithAt && [trimmed hasPrefix:handleWithAt] && ![trimmed containsString:@" "] && ![trimmed containsString:@":"]) {
                return v;
            }

            // 4. Fallback: single-line handle starting with @ in the top header
            if (!fallbackAtLabel && [trimmed hasPrefix:@"@"] && 
                ![trimmed containsString:@" "] && 
                ![trimmed containsString:@":"] && 
                trimmed.length >= 2 && trimmed.length <= 32 &&
                converted.origin.y > 40.0 && converted.origin.y <= 260.0) {
                fallbackAtLabel = v;
            }
        }

        for (UIView *sub in v.subviews) {
            [queue addObject:sub];
        }
    }
    return fallbackAtLabel;
}

// copy profile information (46.5.0: TIKTOKProfileHeaderView was removed by TikTok,
// so the long-press gesture now lives on the profile root view)
- (id)initWithFrame:(CGRect)frame {
    self = %orig;
    if ([BHIManager profileCopy]) {
        [self addHandleLongPress];
    }
    return self;
}
%new - (void)addHandleLongPress {
    UILongPressGestureRecognizer *longPress = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleLongPress:)];
    longPress.minimumPressDuration = 0.5;
    [self addGestureRecognizer:longPress];
}
%new - (void)handleLongPress:(UILongPressGestureRecognizer *)sender {
    if (sender.state == UIGestureRecognizerStateBegan) {
        id rootVC = [self yy_viewController];
        if (![rootVC respondsToSelector:@selector(user)]) { return; }
        AWEUserModel *user = [rootVC user];
        if (!user) { return; }
        NSString *profileInfo = [NSString stringWithFormat:([BHIManager isTurkish] ? @"Takma Ad: %@\nKullanıcı Adı: @%@\nTakipçi: %@\nTakip Edilen: %@\nBiyografi: %@" : @"Nickname: %@\nUsername: @%@\nFollowers: %@\nFollowing: %@\nBio: %@"), user.nickname ?: @"", user.socialName ?: @"", [user followerCount] ?: @0, [user followingCount] ?: @0, user.signature ?: @""];
        NSString *title = [BHIManager localizedString:@"Copy profile information" tr:@"Profil bilgilerini kopyala"];
        NSString *desc = [BHIManager localizedString:@"Do you want to copy profile information to clipboard?" tr:@"Profil bilgilerini panoya kopyalamak istiyor musunuz?"];
        NSString *yes = [BHIManager localizedString:@"Yes" tr:@"Evet"];
        NSString *no = [BHIManager localizedString:@"No" tr:@"Hayır"];
        [%c(AWEUIAlertView) showAlertWithTitle:title description:desc image:nil actionButtonTitle:yes cancelButtonTitle:no actionBlock:^{
            UIPasteboard *pasteboard = [UIPasteboard generalPasteboard];
            pasteboard.string = profileInfo;
        } cancelBlock:nil];
    }
}
%end

%hook TTKProfileOtherViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    if ([BHIManager followStatusBadge]) {
        [self bht_scheduleFollowStatusBadgeUpdateAfterDelay:0.2];
    }
}
- (void)p_refreshHeaderViewAfterFetchUser:(id)arg1 shouldRefreshTabView:(BOOL)arg2 {
    %orig;
    if ([BHIManager followStatusBadge]) {
        [self bht_scheduleFollowStatusBadgeUpdateAfterDelay:0.15];
    }
}
- (void)p_refreshUserData:(id)arg1 {
    %orig;
    if ([BHIManager followStatusBadge]) {
        [self bht_scheduleFollowStatusBadgeUpdateAfterDelay:0.15];
    }
}
%new - (void)bht_scheduleFollowStatusBadgeUpdateAfterDelay:(NSTimeInterval)delay {
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || !strongSelf.isViewLoaded || !strongSelf.view.window) return;
        TTKProfileRootView *rootView = (TTKProfileRootView *)[strongSelf bht_findProfileRootView];
        if (rootView && rootView.window && [rootView respondsToSelector:@selector(bht_updateFollowStatusBadge)]) {
            [rootView bht_updateFollowStatusBadge];
        }
    });
}
%new - (UIView *)bht_findProfileRootView {
    if (!self.isViewLoaded || !self.view) return nil;
    NSMutableArray *q = [NSMutableArray arrayWithObject:self.view];
    while (q.count > 0) {
        UIView *v = q.firstObject;
        [q removeObjectAtIndex:0];
        if ([v isKindOfClass:NSClassFromString(@"TTKProfileRootView")]) {
            return v;
        }
        for (UIView *sub in v.subviews) {
            [q addObject:sub];
        }
    }
    return nil;
}
%end


static __weak BDImageView *sLastActiveStickerView = nil;
static void bht_scheduleTooltipEnrichment(void);
static void bht_injectDownloadIconIntoStickerViewer(UIView *view);
static BDImageView *bht_findStickerImageViewInView(UIView *view);
static void bht_saveCommentStickerFromImageView(BDImageView *imageView);

%hook BDImageView
- (void)layoutSubviews {
    %orig;
    if ([self bht_isCommentSticker]) {
        sLastActiveStickerView = self;
    }
    if ([BHIManager profileSave]) {
        if (![self bht_isCommentSticker]) {
            [self addHandleLongPress];
        }
    }
}
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    %orig;
    if ([self bht_isCommentSticker]) {
        sLastActiveStickerView = self;
        bht_scheduleTooltipEnrichment();
    }
}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    %orig;
    // Sticker tıklandı: viewer sheet açılacak, download ikonunu inject et
    if ([self bht_isCommentSticker] && [BHIManager downloadCommentStickers]) {
        sLastActiveStickerView = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            UIWindow *win = self.window ?: [UIApplication sharedApplication].keyWindow;
            if (win) bht_injectDownloadIconIntoStickerViewer(win);
        });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.60 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            UIWindow *win = self.window ?: [UIApplication sharedApplication].keyWindow;
            if (win) bht_injectDownloadIconIntoStickerViewer(win);
        });
    }
}
%new - (BOOL)bht_isCommentSticker {
    UIView *v = self.superview;
    BOOL insideComment = NO;
    while (v) {
        NSString *className = NSStringFromClass([v class]);
        if ([className containsString:@"CommentMedia"] || 
            [className containsString:@"CommentSticker"] ||
            [className containsString:@"TTKCommentMediaView"] ||
            [className containsString:@"CommentPhoto"]) {
            return YES;
        }
        if ([className containsString:@"CommentPanelCell"] || 
            [className containsString:@"CommentCell"] || 
            [className containsString:@"CommentMainCell"]) {
            insideComment = YES;
        }
        v = v.superview;
    }
    if (insideComment) {
        UIView *p = self.superview;
        while (p) {
            NSString *pName = NSStringFromClass([p class]);
            if ([pName containsString:@"Avatar"] || [pName containsString:@"avatar"]) {
                return NO;
            }
            p = p.superview;
        }
        return YES;
    }
    return NO;
}
%new - (void)addHandleLongPress {
    for (UIGestureRecognizer *gr in self.gestureRecognizers) {
        if ([gr isKindOfClass:[UILongPressGestureRecognizer class]] && gr.view == self) {
            return;
        }
    }
    UILongPressGestureRecognizer *longPress = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleLongPress:)];
    longPress.minimumPressDuration = 0.3;
    [self addGestureRecognizer:longPress];
}
%new - (void)handleLongPress:(UILongPressGestureRecognizer *)sender {
    if (sender.state == UIGestureRecognizerStateBegan) {
        if (![BHIManager profileSave]) return;
        NSString *title = [BHIManager localizedString:@"Save profile image" tr:@"Profil resmini kaydet"];
        NSString *desc = [BHIManager localizedString:@"Do you want to save this image" tr:@"Bu resmi kaydetmek istiyor musunuz?"];
        NSString *yes = [BHIManager localizedString:@"Yes" tr:@"Evet"];
        NSString *no = [BHIManager localizedString:@"No" tr:@"Hayır"];
        [%c(AWEUIAlertView) showAlertWithTitle:title description:desc image:nil actionButtonTitle:yes cancelButtonTitle:no actionBlock:^{
            id baseImg = [self respondsToSelector:@selector(bd_baseImage)] ? [self bd_baseImage] : self.image;
            if (!baseImg) baseImg = self.image;
            if ([baseImg isKindOfClass:[UIImage class]]) {
                UIImageWriteToSavedPhotosAlbum((UIImage *)baseImg, self, @selector(image:didFinishSavingWithError:contextInfo:), nil);
            }
        } cancelBlock:nil];
    }
}
%new - (void)image:(UIImage *)image didFinishSavingWithError:(NSError *)error contextInfo:(void *)contextInfo {
    dispatch_async(dispatch_get_main_queue(), ^{
        Class toastCls = NSClassFromString(@"AWEToast");
        if (error) {
            NSLog(@"Error saving image: %@", error.localizedDescription);
            if ([toastCls respondsToSelector:@selector(showError:)]) {
                [toastCls showError:[BHIManager isTurkish] ? @"Profil Resmi Kaydedilemedi" : @"Failed to Save Profile Image"];
            }
        } else {
            NSLog(@"Image successfully saved to Photos app");
            if ([toastCls respondsToSelector:@selector(showSuccess:)]) {
                [toastCls showSuccess:[BHIManager isTurkish] ? @"Profil Resmi Kaydedildi" : @"Profile Image Saved"];
            }
        }
    });
}
%end

%hook AWEUserNameLabel // fake verification
- (void)layoutSubviews {
    %orig;
    if ([BHIManager fakeVerified]) {
        [self addVerifiedIcon:YES];
    }
}
- (void)addVerifiedIcon:(BOOL)arg1 {
    if ([BHIManager fakeVerified]) {
        %orig(YES);
    } else {
        %orig(arg1);
    }
}
%end

%hook TTTAttributedLabel // copy profile decription
- (void)layoutSubviews {
    %orig;
    if ([BHIManager profileCopy]){
        [self addHandleLongPress];
    }
}
%new - (void)addHandleLongPress {
    UILongPressGestureRecognizer *longPress = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleLongPress:)];
    longPress.minimumPressDuration = 0.3;
    [self addGestureRecognizer:longPress];
}
%new - (void)handleLongPress:(UILongPressGestureRecognizer *)sender {
    if (sender.state == UIGestureRecognizerStateBegan) {
        NSString *profileDescription = [self text];
        NSString *title = [BHIManager localizedString:@"Copy bio" tr:@"Biyografiyi kopyala"];
        NSString *desc = [BHIManager localizedString:@"Do you want to copy this text to clipboard" tr:@"Bu metni panoya kopyalamak istiyor musunuz?"];
        NSString *yes = [BHIManager localizedString:@"Yes" tr:@"Evet"];
        NSString *no = [BHIManager localizedString:@"No" tr:@"Hayır"];
        [%c(AWEUIAlertView) showAlertWithTitle:title description:desc image:nil actionButtonTitle:yes cancelButtonTitle:no actionBlock:^{
             if (profileDescription) {
                 UIPasteboard *pasteboard = [UIPasteboard generalPasteboard];
                 pasteboard.string = profileDescription;
             }
  } cancelBlock:nil];
    }
}
%end

%hook TTKSettingsViewModel
- (NSArray *)sectionViewModelsArray {
    NSArray *sections = %orig;
    if (!sections || sections.count == 0) return sections;

    for (id sec in sections) {
        if ([sec respondsToSelector:@selector(sectionIdentifier)] && 
            [[sec sectionIdentifier] isEqualToString:@"tweakitok_mod_section"]) {
            AWESettingsNormalSectionViewModel *modSec = (AWESettingsNormalSectionViewModel *)sec;
            BOOL tr = [BHIManager isTurkish];
            NSString *headerTitle = tr ? @"TikTok Mod Ayarları" : @"TikTok Mod Settings";
            NSString *rowTitle = tr ? @"TweakiTok Ayarları" : @"TweakiTok Settings";
            if ([modSec respondsToSelector:@selector(setSectionHeaderTitle:)]) {
                modSec.sectionHeaderTitle = headerTitle;
            }
            if ([modSec respondsToSelector:@selector(bhtiktokCell)]) {
                TTKSettingsBaseCellPlugin *cellPlugin = [modSec bhtiktokCell];
                if (cellPlugin && [cellPlugin respondsToSelector:@selector(itemModel)]) {
                    AWESettingItemModel *im = [cellPlugin itemModel];
                    if (im && ![im.title isEqualToString:rowTitle]) {
                        [im setTitle:rowTitle];
                        [im setDetail:rowTitle];
                        if ([cellPlugin respondsToSelector:@selector(setItemModel:)]) {
                            [cellPlugin setItemModel:im];
                        }
                    }
                }
            }
            return sections;
        }
    }

    // Locate the "Aktivite" / "Activity" section to place TweakiTok right above it (under "Ayarlar ve gizlilik")
    AWESettingsNormalSectionViewModel *activitySec = nil;
    NSUInteger targetIndex = NSNotFound;
    for (NSUInteger i = 0; i < sections.count; i++) {
        id sec = sections[i];
        NSString *title = [sec respondsToSelector:@selector(sectionHeaderTitle)] ? [sec sectionHeaderTitle] : nil;
        NSString *ident = [sec respondsToSelector:@selector(sectionIdentifier)] ? [sec sectionIdentifier] : nil;
        if ((title && ([title localizedCaseInsensitiveContainsString:@"Aktivit"] || [title localizedCaseInsensitiveContainsString:@"Activit"])) ||
            (ident && [ident localizedCaseInsensitiveContainsString:@"activ"])) {
            activitySec = (AWESettingsNormalSectionViewModel *)sec;
            targetIndex = i;
            break;
        }
    }
    if (targetIndex == NSNotFound) {
        // Fallback: place before the first section that has a visible header title
        for (NSUInteger i = 0; i < sections.count; i++) {
            id sec = sections[i];
            NSString *title = [sec respondsToSelector:@selector(sectionHeaderTitle)] ? [sec sectionHeaderTitle] : nil;
            if (title && title.length > 0) {
                activitySec = (AWESettingsNormalSectionViewModel *)sec;
                targetIndex = i;
                break;
            }
        }
    }
    if (targetIndex == NSNotFound) {
        targetIndex = sections.count > 1 ? 1 : 0;
    }

    id context = nil;
    if (activitySec && [activitySec respondsToSelector:@selector(context)]) {
        context = activitySec.context;
    } else {
        id firstSec = sections.firstObject;
        if ([firstSec respondsToSelector:@selector(context)]) {
            context = [firstSec context];
        }
    }

    Class secClass = activitySec ? [activitySec class] : %c(AWESettingsNormalSectionViewModel);
    AWESettingsNormalSectionViewModel *modSection = [[secClass alloc] init];
    if ([modSection respondsToSelector:@selector(setSectionIdentifier:)]) {
        modSection.sectionIdentifier = @"tweakitok_mod_section";
    }
    BOOL tr = [BHIManager isTurkish];
    if ([modSection respondsToSelector:@selector(setSectionHeaderTitle:)]) {
        modSection.sectionHeaderTitle = tr ? @"TikTok Mod Ayarları" : @"TikTok Mod Settings";
    }
    if (context && [modSection respondsToSelector:@selector(setContext:)]) {
        modSection.context = context;
    }

    NSMutableArray *newSections = [sections mutableCopy];
    [newSections insertObject:modSection atIndex:targetIndex];
    return [newSections copy];
}
%end

%hook TTKSettingsBaseCellPlugin
- (void)didSelectItemAtIndex:(NSInteger)index {
    AWESettingItemModel *im = nil;
    if ([self respondsToSelector:@selector(itemModel)]) {
        im = [self itemModel];
    }
    NSString *t = im.title;
    if ((im && im.type == 99) || [t isEqualToString:@"TweakiTok Ayarları"] || [t isEqualToString:@"TweakiTok Settings"]) {
        UIViewController *top = topMostController();
        ViewController *vc = [[ViewController alloc] init];
        UINavigationController *BHTikTokSettings = [[UINavigationController alloc] initWithRootViewController:vc];
        if (@available(iOS 13.0, *)) {
            if (top.view.window.traitCollection.userInterfaceStyle) {
                BHTikTokSettings.overrideUserInterfaceStyle = top.view.window.traitCollection.userInterfaceStyle;
            }
        }
        [top presentViewController:BHTikTokSettings animated:true completion:nil];
        return;
    }
    %orig;
}
%end

%hook AWESettingsNormalSectionViewModel
%property (nonatomic, strong) TTKSettingsBaseCellPlugin *bhtiktokCell;

- (NSString *)sectionHeaderTitle {
    if ([self.sectionIdentifier isEqualToString:@"tweakitok_mod_section"]) {
        BOOL tr = [BHIManager isTurkish];
        return tr ? @"TikTok Mod Ayarları" : @"TikTok Mod Settings";
    }
    return %orig;
}

- (NSArray *)modelsArray {
    if ([self.sectionIdentifier isEqualToString:@"tweakitok_mod_section"]) {
        BOOL tr = [BHIManager isTurkish];
        NSString *title = tr ? @"TweakiTok Ayarları" : @"TweakiTok Settings";
        TTKSettingsBaseCellPlugin *BHTikTokSettingsPluginCell = [[%c(TTKSettingsBaseCellPlugin) alloc] initWithPluginContext:self.context];

        AWESettingItemModel *BHTikTokSettingsItemModel = [[%c(AWESettingItemModel) alloc] initWithIdentifier:@"bhtiktok_settings"];
        [BHTikTokSettingsItemModel setTitle:title];
        [BHTikTokSettingsItemModel setDetail:title];
        [BHTikTokSettingsItemModel setIconImage:[UIImage systemImageNamed:@"gear"]];
        [BHTikTokSettingsItemModel setType:99];

        [BHTikTokSettingsPluginCell setItemModel:BHTikTokSettingsItemModel];
        self.bhtiktokCell = BHTikTokSettingsPluginCell;
        return @[self.bhtiktokCell];
    }
    return %orig;
}
%end

static void reloadTikTokSettingsTables(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        BOOL tr = [BHIManager isTurkish];
        NSString *targetTitle = tr ? @"TweakiTok Ayarları" : @"TweakiTok Settings";
        NSString *targetHeader = tr ? @"TikTok Mod Ayarları" : @"TikTok Mod Settings";
        
        for (UIWindowScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if ([scene isKindOfClass:[UIWindowScene class]]) {
                for (UIWindow *w in scene.windows) {
                    NSMutableArray *queue = [NSMutableArray arrayWithObject:w];
                    while (queue.count > 0) {
                        UIView *v = queue.firstObject;
                        [queue removeObjectAtIndex:0];
                        if ([v isKindOfClass:[UILabel class]]) {
                            UILabel *lbl = (UILabel *)v;
                            if ([lbl.text isEqualToString:@"TweakiTok Ayarları"] || [lbl.text isEqualToString:@"TweakiTok Settings"]) {
                                lbl.text = targetTitle;
                            } else if ([lbl.text isEqualToString:@"TikTok Mod Ayarları"] || [lbl.text isEqualToString:@"TikTok Mod Settings"]) {
                                lbl.text = targetHeader;
                            }
                        }
                        if ([v isKindOfClass:[UITableView class]]) {
                            [(UITableView *)v reloadData];
                        }
                        if ([v isKindOfClass:[UICollectionView class]]) {
                            [(UICollectionView *)v reloadData];
                        }
                        [queue addObjectsFromArray:v.subviews];
                    }
                }
            }
        }
    });
}

%hook TTKSettingsBaseViewController
- (void)viewWillAppear:(BOOL)animated {
    %orig;
    id selfObj = (id)self;
    if ([selfObj respondsToSelector:@selector(tableView)]) {
        #pragma clang diagnostic push
        #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        id tv = [selfObj performSelector:@selector(tableView)];
        #pragma clang diagnostic pop
        if ([tv isKindOfClass:[UITableView class]]) {
            [(UITableView *)tv reloadData];
        }
    }
}
%end

%hook AWESettingBaseViewController
- (void)viewWillAppear:(BOOL)animated {
    %orig;
    id selfObj = (id)self;
    if ([selfObj respondsToSelector:@selector(tableView)]) {
        #pragma clang diagnostic push
        #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        id tv = [selfObj performSelector:@selector(tableView)];
        #pragma clang diagnostic pop
        if ([tv isKindOfClass:[UITableView class]]) {
            [(UITableView *)tv reloadData];
        }
    }
}
%end

%hook SparkViewController // alwaysOpenSafari
- (void)viewWillAppear:(BOOL)animated {
    if (![BHIManager alwaysOpenSafari]) {
        return %orig;
    }
    
    // NSURL *url = self.originURL;
    NSURLComponents *components = [NSURLComponents componentsWithURL:self.originURL resolvingAgainstBaseURL:NO];
    NSString *searchParameter = @"url";
    NSString *searchValue = nil;
    
    for (NSURLQueryItem *queryItem in components.queryItems) {
        if ([queryItem.name isEqualToString:searchParameter]) {
            searchValue = queryItem.value;
            break;
        }
    }
    
    // In-app browser is used for two-factor authentication with security key,
    // login will not complete successfully if it's redirected to Safari
    // if ([urlStr containsString:@"twitter.com/account/"] || [urlStr containsString:@"twitter.com/i/flow/"]) {
    //     return %orig;
    // }

    if (searchValue) {
        [[UIApplication sharedApplication] openURL:[NSURL URLWithString:searchValue] options:@{} completionHandler:nil];
        [self didTapCloseButton];
    } else {
        return %orig;
    }
}
%end

%hook CTCarrier // changes country 
- (NSString *)mobileCountryCode {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return selectedRegion[@"mcc"];
        }
        return %orig;
    }
    return %orig;
}

- (void)setIsoCountryCode:(NSString *)arg1 {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return %orig(selectedRegion[@"code"]);
        }
        return %orig(arg1);
    }
    return %orig(arg1);
}

- (NSString *)isoCountryCode {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return selectedRegion[@"code"];
        }
        return %orig;
    }
    return %orig;
}

- (NSString *)mobileNetworkCode {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return selectedRegion[@"mnc"];
        }
        return %orig;
    }
    return %orig;
}
%end
%hook TTKStoreRegionService
- (id)storeRegion {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return [selectedRegion[@"code"] lowercaseString];
        }
        return %orig;
    }
    return %orig;
}
- (id)getStoreRegion {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return [selectedRegion[@"code"] lowercaseString];
        }
        return %orig;
    }
    return %orig;
}
- (void)setStoreRegion:(id)arg1 {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return %orig([selectedRegion[@"code"] lowercaseString]);
        }
        return %orig(arg1);
    }
    return %orig(arg1);
}
%end
%hook TIKTOKRegionManager
+ (NSString *)systemRegion {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return selectedRegion[@"code"];
        }
        return %orig;
    }
    return %orig;
}
+ (id)region {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return selectedRegion[@"code"];
        }
        return %orig;
    }
    return %orig;
}
+ (id)mccmnc {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return [NSString stringWithFormat:@"%@%@", selectedRegion[@"mcc"], selectedRegion[@"mnc"]];
        }
        return %orig;
    }
    return %orig;
}
+ (id)storeRegion {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return selectedRegion[@"code"];
        }
        return %orig;
    }
    return %orig;
}
+ (id)currentRegionV2 {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return selectedRegion[@"code"];
        }
        return %orig;
    }
    return %orig;
}
+ (id)localRegion {
        if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return selectedRegion[@"code"];
        }
        return %orig;
    }
    return %orig;
}

%end

// 46.5.0: belt-and-braces coverage for the newer store-region managers found in the 46.5.0
// binary. Same spoofing pattern as the other region hooks; any selector a class does not
// actually implement simply fails to hook (harmless no-op).
%hook TTKStoreRegionManager
- (id)storeRegion {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return [selectedRegion[@"code"] lowercaseString];
        }
        return %orig;
    }
    return %orig;
}
- (void)setStoreRegion:(id)arg1 {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return %orig([selectedRegion[@"code"] lowercaseString]);
        }
        return %orig(arg1);
    }
    return %orig(arg1);
}
- (id)getStoreRegion {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return [selectedRegion[@"code"] lowercaseString];
        }
        return %orig;
    }
    return %orig;
}
- (id)getStoreRegionUpperCase {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return selectedRegion[@"code"];
        }
        return %orig;
    }
    return %orig;
}
- (id)appStoreRegion {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return selectedRegion[@"code"];
        }
        return %orig;
    }
    return %orig;
}
- (void)setAppStoreRegion:(id)arg1 {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return %orig(selectedRegion[@"code"]);
        }
        return %orig(arg1);
    }
    return %orig(arg1);
}
- (id)appSettingStoreRegion {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return selectedRegion[@"code"];
        }
        return %orig;
    }
    return %orig;
}
- (id)userStoreRegion {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return selectedRegion[@"code"];
        }
        return %orig;
    }
    return %orig;
}
- (id)ttStoreRegion {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return selectedRegion[@"code"];
        }
        return %orig;
    }
    return %orig;
}
- (id)individualAccountStoreRegion {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return selectedRegion[@"code"];
        }
        return %orig;
    }
    return %orig;
}
- (void)setIndividualAccountStoreRegion:(id)arg1 {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return %orig(selectedRegion[@"code"]);
        }
        return %orig(arg1);
    }
    return %orig(arg1);
}
%end

%hook TTRegionManager
- (id)region {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return selectedRegion[@"code"];
        }
        return %orig;
    }
    return %orig;
}
- (void)setRegion:(id)arg1 {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return %orig(selectedRegion[@"code"]);
        }
        return %orig(arg1);
    }
    return %orig(arg1);
}
- (id)systemRegion {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return selectedRegion[@"code"];
        }
        return %orig;
    }
    return %orig;
}
- (id)localRegion {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return selectedRegion[@"code"];
        }
        return %orig;
    }
    return %orig;
}
- (id)currentAppRegion {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return selectedRegion[@"code"];
        }
        return %orig;
    }
    return %orig;
}
- (void)setCurrentAppRegion:(id)arg1 {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return %orig(selectedRegion[@"code"]);
        }
        return %orig(arg1);
    }
    return %orig(arg1);
}
- (id)storeRegion {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return [selectedRegion[@"code"] lowercaseString];
        }
        return %orig;
    }
    return %orig;
}
- (void)setStoreRegion:(id)arg1 {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return %orig([selectedRegion[@"code"] lowercaseString]);
        }
        return %orig(arg1);
    }
    return %orig(arg1);
}
- (id)getStoreRegion {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return [selectedRegion[@"code"] lowercaseString];
        }
        return %orig;
    }
    return %orig;
}
- (id)appStoreRegion {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return selectedRegion[@"code"];
        }
        return %orig;
    }
    return %orig;
}
- (void)setAppStoreRegion:(id)arg1 {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return %orig(selectedRegion[@"code"]);
        }
        return %orig(arg1);
    }
    return %orig(arg1);
}
%end

// 46.5.0: surface TikTok's hidden official account-region-change entry (PNSChangeRegion SDK).
// Hook targets verified by walking the ObjC metadata of MusicallyCore (46.5.0): the gates are
// ObjC properties on these exact classes. (Earlier attempts hooked TTK* manager names, which are
// pure Swift classes invisible to objc_getClass — those hooks were silent no-ops.)
// The server still validates the actual migration (IP/eligibility/cooldown); this only reveals the UI.
%hook PNSChangeRegionSettingsModel
- (BOOL)isChangeRegionEnabled {
    if ([BHIManager showRegionChangeOption]) {
        return YES;
    }
    return %orig;
}
%end

%hook PNSChangeRegionSettingsModelV2
- (BOOL)isChangeRegionEnabled {
    if ([BHIManager showRegionChangeOption]) {
        return YES;
    }
    return %orig;
}
%end

%hook PNSChangeRegionCountryModelV2
- (BOOL)hasEntranceShowInfo {
    if ([BHIManager showRegionChangeOption]) {
        return YES;
    }
    return %orig;
}
- (NSInteger)entranceShowType {
    if ([BHIManager showRegionChangeOption]) {
        NSInteger orig = %orig;
        return orig == 0 ? 1 : orig;
    }
    return %orig;
}
%end

// 46.5.0: TTKPassportAppStoreRegionModel was removed by TikTok (replaced by PNSAppStoreRegion*
// network response DTOs, which are not consulted for region). Region spoofing remains covered by
// the CTCarrier / TTKStoreRegionService / TIKTOKRegionManager / ATSRegionCacheManager /
// TTKStoreRegionModel / TTInstallIDManager / BDInstallGlobalConfig hooks in this file.

%hook ATSRegionCacheManager
- (id)getRegion {
 if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return [selectedRegion[@"code"] lowercaseString];
        }
        return %orig;
    }
    return %orig;
}
- (id)storeRegionFromCache {
 if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return [selectedRegion[@"code"] lowercaseString];
        }
        return %orig;
    }
    return %orig;
}
- (id)storeRegionFromTTNetNotification:(id)arg1 {
 if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return [selectedRegion[@"code"] lowercaseString];
        }
        return %orig;
    }
    return %orig;
}
- (void)setRegion:(id)arg1 {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return %orig([selectedRegion[@"code"] lowercaseString]);
        }
        return %orig(arg1);
    }
    return %orig(arg1);
}
- (id)region {
 if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return [selectedRegion[@"code"] lowercaseString];
        }
        return %orig;
    }
    return %orig;
}
%end

%hook TTKStoreRegionModel
- (id)storeRegion {
 if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return selectedRegion[@"code"];
        }
        return %orig;
    }
    return %orig;
}
- (void)setStoreRegion:(id)arg1 {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return %orig(selectedRegion[@"code"]);
        }
        return %orig(arg1);
    }
    return %orig(arg1);
}
%end

%hook TTInstallIDManager
- (id)currentAppRegion {
 if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return selectedRegion[@"code"];
        }
        return %orig;
    }
    return %orig;
}
- (void)setCurrentAppRegion:(id)arg1 {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return %orig(selectedRegion[@"code"]);
        }
        return %orig(arg1);
    }
    return %orig(arg1);
}
%end

%hook BDInstallGlobalConfig
- (id)currentAppRegion {
 if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return selectedRegion[@"code"];
        }
        return %orig;
    }
    return %orig;
}
- (void)setCurrentAppRegion:(id)arg1 {
    if ([BHIManager regionChangingEnabled]) {
        if ([BHIManager selectedRegion]) {
            NSDictionary *selectedRegion = [BHIManager selectedRegion];
            return %orig(selectedRegion[@"code"]);
        }
        return %orig(arg1);
    }
    return %orig(arg1);
}
%end

%hook ACCCreationPublishAction
- (BOOL)is_open_hd {
    if ([BHIManager uploadHD]) {
        return 1;
    }
    return %orig;
}
- (void)setIs_open_hd:(BOOL)arg1 {
    if ([BHIManager uploadHD]) {
        %orig(1);
    }
    else {
        return %orig;
    }
}
- (BOOL)is_have_hd {
    if ([BHIManager uploadHD]) {
        return 1;
    }
    return %orig;
}
- (void)setIs_have_hd:(BOOL)arg1 {
    if ([BHIManager uploadHD]) {
        %orig(1);
    }
    else {
        return %orig;
    }
}

%end

%hook TTKCommentPanelViewController
- (void)viewDidLoad {
    %orig;
    if ([BHIManager transparentCommnet]){
        UIView *commnetView = [self view];
        [commnetView setAlpha:0.90];
    }
}
- (void)viewDidDisappear:(BOOL)animated {
    %orig;
    [sAutoTranslatedCommentIDs removeAllObjects];
}
%end

%hook AWEAwemeModel // no ads, show porgress bar
- (id)initWithDictionary:(id)arg1 error:(id *)arg2 {
    id orig = %orig;
    return [BHIManager hideAds] && self.isAds ? nil : orig;
}
- (id)init {
    id orig = %orig;
    return [BHIManager hideAds] && self.isAds ? nil : orig;
}

- (BOOL)progressBarDraggable {
    return [BHIManager progressBar] || %orig;
}
- (BOOL)progressBarVisible {
    return [BHIManager progressBar] || %orig;
}
- (BOOL)canDragProgressBar {
    return [BHIManager progressBar] || %orig;
}
- (BOOL)showProgressBar {
    return [BHIManager progressBar] || %orig;
}
- (void)live_callInitWithDictyCategoryMethod:(id)arg1 {
    if (![BHIManager disableLive]) {
        %orig;
    }
}
+ (id)liveStreamURLJSONTransformer {
    if ([BHIManager disableLive]) {
        return nil;
    }
    return %orig;
}
+ (id)relatedLiveJSONTransformer {
    if ([BHIManager disableLive]) {
        return nil;
    }
    return %orig;
}
+ (id)rawModelFromLiveRoomModel:(id)arg1 {
    return %orig;
}
+ (id)aweLiveRoom_subModelPropertyKey {
    return %orig;
}
%end

%hook AWEPlayInteractionWarningElementView
- (id)warningImage {
    if ([BHIManager disableWarnings]) {
        return nil;
    }
    return %orig;
}
- (id)warningLabel {
    if ([BHIManager disableWarnings]) {
        return nil;
    }
    return %orig;
}
%end

static NSString *bht_formatPublishDate(NSTimeInterval timestamp) {
    if (timestamp <= 0) return @"";
    NSDate *date = [NSDate dateWithTimeIntervalSince1970:timestamp];
    NSTimeInterval diff = [[NSDate date] timeIntervalSinceDate:date];
    if (diff < 0) diff = 0;
    
    BOOL tr = [BHIManager isTurkish];
    if (diff < 60) {
        return tr ? @"az önce" : @"just now";
    } else if (diff < 3600) {
        int m = (int)(diff / 60);
        return tr ? [NSString stringWithFormat:@"%dd önce", m] : [NSString stringWithFormat:@"%dm ago", m];
    } else if (diff < 86400) {
        int h = (int)(diff / 3600);
        return tr ? [NSString stringWithFormat:@"%ds önce", h] : [NSString stringWithFormat:@"%dh ago", h];
    } else if (diff < 86400 * 7) {
        int d = (int)(diff / 86400);
        return tr ? [NSString stringWithFormat:@"%dg önce", d] : [NSString stringWithFormat:@"%dd ago", d];
    } else if (diff < 86400 * 30) {
        int w = (int)(diff / (86400 * 7));
        return tr ? [NSString stringWithFormat:@"%dh önce", w] : [NSString stringWithFormat:@"%dw ago", w];
    } else {
        NSDateFormatter *df = [[NSDateFormatter alloc] init];
        [df setDateFormat:@"dd.MM.yyyy HH:mm"];
        return [df stringFromDate:date];
    }
}

%hook TUXLabel
- (void)setText:(NSString*)arg1 {
    BOOL isAuthorButton = NO;
    id rootVC = nil;
    if ([[[self superview] superview] isKindOfClass:%c(AWEPlayInteractionAuthorUserNameButton)]) {
        isAuthorButton = YES;
        rootVC = [[[self superview] superview] yy_viewController];
    } else if ([[self superview] isKindOfClass:%c(AWEPlayInteractionAuthorUserNameButton)]) {
        isAuthorButton = YES;
        rootVC = [[self superview] yy_viewController];
    }

    if (isAuthorButton) {
        AWEAwemeModel *model = nil;
        if (rootVC && [rootVC respondsToSelector:@selector(model)]) {
            #pragma clang diagnostic push
            #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
            id m = [rootVC performSelector:@selector(model)];
            #pragma clang diagnostic pop
            if ([m isKindOfClass:%c(AWEAwemeModel)]) {
                model = (AWEAwemeModel *)m;
            }
        }
        if (!model) {
            model = bht_getAwemeModelFromView(self);
        }

        NSString *baseName = arg1;
        if (baseName.length > 0) {
            if ([baseName containsString:@" • "]) {
                baseName = [baseName componentsSeparatedByString:@" • "].firstObject;
            } else if ([baseName containsString:@" · "]) {
                baseName = [baseName componentsSeparatedByString:@" · "].firstObject;
            }
        }

        if ([BHIManager showUsername] && model.author.socialName.length > 0) {
            baseName = model.author.socialName;
        }

        NSString *finalText = (baseName && baseName.length > 0) ? baseName : arg1;

        if ([BHIManager alwaysShowPublishDate] && model.createTime != nil && [model.createTime doubleValue] > 0) {
            NSString *formattedDate = bht_formatPublishDate([model.createTime doubleValue]);
            if (formattedDate.length > 0) {
                finalText = [NSString stringWithFormat:@"%@ • %@", finalText, formattedDate];
            }
        }

        if ([BHIManager uploadRegion] && model && model.region.length > 0) {
            NSString *flagEmoji = bht_emojiForCountryCode(model.region);
            if (flagEmoji.length > 0) {
                finalText = [NSString stringWithFormat:@"%@ • %@", finalText, flagEmoji];
            }
        }

        %orig(finalText);
        return;
    }
    %orig(arg1);
}
%end

%hook AWENewFeedTableViewController
- (BOOL)disablePullToRefreshGestureRecognizer {
    if ([BHIManager disablePullToRefresh]){
        return 1;
    }
    return %orig;
}

%end


%hook TTVideoEngine
- (void)play {
    sCurrentActiveVideoEngine = self;
    bht_startPlaybackTracker(self);
    %orig;
    if ([BHIManager progressBar]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            UIViewController *top = topMostController();
            if (top && [NSStringFromClass([top class]) containsString:@"Story"]) {
                if ([top respondsToSelector:@selector(bht_layoutStoryProgressBar)]) {
                    [top performSelector:@selector(bht_layoutStoryProgressBar)];
                }
            }
        });
    }
}
- (void)pause {
    %orig;
    if ([BHIManager resumeVideoPlayback]) {
        NSTimeInterval curr = [self currentPlaybackTime];
        NSTimeInterval dur = [self duration];
        if (curr >= 3.5) {
            bht_recordCurrentPlaybackPosition(curr, dur);
        }
    }
}
- (void)stop {
    %orig;
    bht_stopPlaybackTracker();
}
- (void)setCurrentPlaybackTime:(NSTimeInterval)time complete:(id)complete {
    %orig(time, complete);
    if ([BHIManager resumeVideoPlayback] && time >= 3.5) {
        bht_recordCurrentPlaybackPosition(time, [self duration]);
    }
}
- (void)setCurrentPlaybackTime:(NSTimeInterval)time {
    %orig(time);
    if ([BHIManager resumeVideoPlayback] && time >= 3.5) {
        bht_recordCurrentPlaybackPosition(time, [self duration]);
    }
}
%end

%hook AWEPlayInteractionProgressManager
- (void)updateProgressSliderWithTime:(double)time totalDuration:(double)duration {
    %orig(time, duration);
    if ([BHIManager resumeVideoPlayback] && time >= 3.5) {
        bht_recordCurrentPlaybackPosition(time, duration);
    }
}
- (void)progressSliderTouchEnded:(id)arg1 isFullScreenSeekGesture:(BOOL)arg2 {
    %orig(arg1, arg2);
    if ([BHIManager resumeVideoPlayback]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            double curr = 0;
            double dur = 0;
            if (sCurrentActiveAwemeBaseVC && [sCurrentActiveAwemeBaseVC respondsToSelector:@selector(currentPlaybackTime)]) {
                curr = [sCurrentActiveAwemeBaseVC currentPlaybackTime];
            }
            if (curr <= 0 && sCurrentActiveVideoEngine) {
                curr = [sCurrentActiveVideoEngine currentPlaybackTime];
                dur = [sCurrentActiveVideoEngine duration];
            }
            if (curr >= 3.5) {
                bht_recordCurrentPlaybackPosition(curr, dur);
                sDidResumeCurrentItem = YES;
            }
        });
    }
}
%end

%hook AWEVideoControlModel
- (BOOL)canDragProgressBar {
    return [BHIManager progressBar] || %orig;
}
- (BOOL)showProgressBar {
    return [BHIManager progressBar] || %orig;
}
%end

static NSString *bht_getAwemeItemID(AWEAwemeBaseViewController *vc) {
    if (!vc) return nil;
    if ([vc respondsToSelector:@selector(model)]) {
        AWEAwemeModel *m = vc.model;
        if (m && [m respondsToSelector:@selector(itemID)] && m.itemID.length > 0) {
            return m.itemID;
        }
    }
    return nil;
}

static void bht_savePlaybackPosition(NSString *itemID, double curr, double total) {
    if (![BHIManager resumeVideoPlayback] || !itemID || itemID.length == 0) return;
    
    // Only save if watched at least 3.5s and not within 1.5s of the video end
    if (curr >= 3.5 && (total <= 0 || curr < (total - 1.5))) {
        if (!sSavedPlaybackPositions) {
            sSavedPlaybackPositions = [[NSMutableDictionary alloc] init];
        }
        if (sSavedPlaybackPositions.count > 300) {
            NSArray *keys = [sSavedPlaybackPositions allKeys];
            for (NSUInteger i = 0; i < 100 && i < keys.count; i++) {
                [sSavedPlaybackPositions removeObjectForKey:keys[i]];
            }
        }
        sSavedPlaybackPositions[itemID] = @(curr);
    } else if (total > 0 && curr >= (total - 1.5)) {
        if (sSavedPlaybackPositions) {
            [sSavedPlaybackPositions removeObjectForKey:itemID];
        }
    }
}

static void bht_recordCurrentPlaybackPosition(double time, double duration) {
    if (![BHIManager resumeVideoPlayback]) return;
    NSString *itemID = sCurrentActiveAwemeItemID;
    if (!itemID || itemID.length == 0) {
        if (sCurrentActiveAwemeBaseVC) {
            itemID = bht_getAwemeItemID(sCurrentActiveAwemeBaseVC);
        }
    }
    if (itemID.length > 0) {
        bht_savePlaybackPosition(itemID, time, duration);
    }
}

static void bht_savePlaybackPositionFromVC(AWEAwemeBaseViewController *vc) {
    if (![BHIManager resumeVideoPlayback] || !vc) return;
    NSString *itemID = bht_getAwemeItemID(vc);
    if (!itemID || itemID.length == 0) return;
    
    double curr = 0;
    if ([vc respondsToSelector:@selector(currentPlaybackTime)]) {
        curr = [vc currentPlaybackTime];
    }
    if (curr <= 0 && [vc respondsToSelector:@selector(videoController)]) {
        id player = [vc videoController];
        if (player && [player respondsToSelector:@selector(currentPlaybackTime)]) {
            curr = [player currentPlaybackTime];
        }
    }
    
    double total = 0;
    if ([vc respondsToSelector:@selector(videoController)]) {
        id player = [vc videoController];
        if (player && [player respondsToSelector:@selector(totalDuration)]) {
            total = [player totalDuration];
        }
    }
    if (total <= 0 && [vc respondsToSelector:@selector(model)] && vc.model.video.duration) {
        total = [vc.model.video.duration doubleValue] / 1000.0;
    }
    
    bht_savePlaybackPosition(itemID, curr, total);
}

static void bht_onActiveVideoChanged(AWEAwemeBaseViewController *newVC) {
    if (sCurrentActiveAwemeBaseVC && sCurrentActiveAwemeBaseVC != newVC) {
        bht_savePlaybackPositionFromVC(sCurrentActiveAwemeBaseVC);
    }
    sCurrentActiveAwemeBaseVC = newVC;
    sCurrentActiveAwemeItemID = [bht_getAwemeItemID(newVC) copy];
    sDidResumeCurrentItem = NO;
    sResumeSeq++;
}

static void bht_stopPlaybackTracker(void) {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            bht_stopPlaybackTracker();
        });
        return;
    }
    if (sPlaybackPollTimer) {
        dispatch_source_t timerToCancel = sPlaybackPollTimer;
        sPlaybackPollTimer = nil;
        dispatch_source_cancel(timerToCancel);
    }
}

static void bht_startPlaybackTracker(TTVideoEngine *engine) {
    if (![NSThread isMainThread]) {
        __weak TTVideoEngine *weakEng = engine;
        dispatch_async(dispatch_get_main_queue(), ^{
            bht_startPlaybackTracker(weakEng);
        });
        return;
    }
    bht_stopPlaybackTracker();
    if (![BHIManager resumeVideoPlayback] || !engine) return;
    
    dispatch_source_t timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    if (timer) {
        sPlaybackPollTimer = timer;
        dispatch_source_set_timer(timer, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), (uint64_t)(0.35 * NSEC_PER_SEC), (uint64_t)(0.1 * NSEC_PER_SEC));
        __weak TTVideoEngine *weakEngine = engine;
        dispatch_source_set_event_handler(timer, ^{
            TTVideoEngine *strongEngine = weakEngine;
            if (!strongEngine || strongEngine != sCurrentActiveVideoEngine) {
                bht_stopPlaybackTracker();
                return;
            }
            double curr = [strongEngine currentPlaybackTime];
            double dur = [strongEngine duration];
            if (curr >= 3.5) {
                bht_recordCurrentPlaybackPosition(curr, dur);
            }
        });
        dispatch_resume(timer);
    }
}

static void bht_performSingleSeek(AWEAwemeBaseViewController *vc, TTVideoEngine *engine, double targetTime) {
    if (targetTime < 3.5) return;
    
    id player = nil;
    if (vc && [vc respondsToSelector:@selector(videoController)]) {
        player = [vc videoController];
    }
    
    // Seek EITHER high-level player OR engine directly. Never both simultaneously to avoid seek collision / black screen!
    if (player && [player respondsToSelector:@selector(seekToTime:completion:renderCompletion:)]) {
        [player seekToTime:targetTime completion:nil renderCompletion:nil];
    } else if (player && [player respondsToSelector:@selector(seekToTime:completion:)]) {
        [player seekToTime:targetTime completion:nil];
    } else if (player && [player respondsToSelector:@selector(seekToTime:)]) {
        [player performSelector:@selector(seekToTime:) withObject:@(targetTime)];
    } else if (engine) {
        if ([engine respondsToSelector:@selector(setCurrentPlaybackTime:complete:)]) {
            [engine setCurrentPlaybackTime:targetTime complete:nil];
        } else if ([engine respondsToSelector:@selector(setCurrentPlaybackTime:)]) {
            [engine setCurrentPlaybackTime:targetTime];
        }
    }
}

static void bht_prepareDefaultSeekTimeForVC(AWEAwemeBaseViewController *vc) {
    if (!vc) return;
    NSString *itemID = bht_getAwemeItemID(vc);
    NSNumber *savedTimeNum = (itemID.length > 0 && sSavedPlaybackPositions) ? sSavedPlaybackPositions[itemID] : nil;
    double targetTime = savedTimeNum ? [savedTimeNum doubleValue] : 0.0;
    if (targetTime >= 3.5) {
        if ([vc respondsToSelector:@selector(setDefaultSeekToTime:)]) {
            [vc setDefaultSeekToTime:targetTime];
        }
    } else {
        if ([vc respondsToSelector:@selector(setDefaultSeekToTime:)]) {
            [vc setDefaultSeekToTime:0.0];
        }
    }
}

static void bht_applyResumePlaybackToVC(AWEAwemeBaseViewController *vc) {
    if (![BHIManager resumeVideoPlayback] || !vc) return;
    
    NSString *itemID = bht_getAwemeItemID(vc);
    if (!itemID || itemID.length == 0) return;
    
    NSNumber *savedTimeNum = sSavedPlaybackPositions ? sSavedPlaybackPositions[itemID] : nil;
    double targetTime = savedTimeNum ? [savedTimeNum doubleValue] : 0.0;
    
    if (targetTime < 3.5) {
        if ([vc respondsToSelector:@selector(setDefaultSeekToTime:)]) {
            [vc setDefaultSeekToTime:0.0];
        }
        return;
    }
    
    // 1. Pre-set TikTok's native defaultSeekToTime for smooth startup
    if ([vc respondsToSelector:@selector(setDefaultSeekToTime:)]) {
        [vc setDefaultSeekToTime:targetTime];
    }
    
    if (sDidResumeCurrentItem) return;
    sDidResumeCurrentItem = YES;
    
    // 2. Schedule ONE single fallback verification check at 0.40s in case defaultSeekToTime wasn't picked up
    uint64_t currentSeq = ++sResumeSeq;
    __weak typeof(vc) weakVC = vc;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.40 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (sResumeSeq != currentSeq) return;
        AWEAwemeBaseViewController *strongVC = weakVC;
        if (!strongVC || strongVC != sCurrentActiveAwemeBaseVC) return;
        
        NSString *currID = bht_getAwemeItemID(strongVC);
        if (![currID isEqualToString:itemID]) return;
        
        double curr = 0;
        if ([strongVC respondsToSelector:@selector(currentPlaybackTime)]) {
            curr = [strongVC currentPlaybackTime];
        }
        if (curr <= 0 && [strongVC respondsToSelector:@selector(videoController)]) {
            id player = [strongVC videoController];
            if (player && [player respondsToSelector:@selector(currentPlaybackTime)]) {
                curr = [player currentPlaybackTime];
            }
        }
        
        if (curr < 1.5) {
            bht_performSingleSeek(strongVC, sCurrentActiveVideoEngine, targetTime);
        }
    });
}

%hook AWEPlayVideoPlayerController // auto play next video and stop looping video
- (void)play {
    sCurrentActivePlayerController = self;
    %orig;
}
- (void)updatePlayerIfNeeded {
    sCurrentActivePlayerController = self;
    %orig;
}
- (void)playerWillLoopPlaying:(id)arg1 {
    if ([BHIManager autoPlay]) {
        if ([self.container.parentViewController isKindOfClass:%c(AWENewFeedTableViewController)]) {
            [((AWENewFeedTableViewController *)self.container.parentViewController) scrollToNextVideo];
            return;
        }
    }
    %orig;
}
- (BOOL)loop {
    if ([BHIManager stopPlay]) {
        return 0;
    }
    return %orig; 
}
- (void)setLoop:(BOOL)arg1 {
    if ([BHIManager stopPlay]) {
        %orig(0);
    }else {
        %orig;
    }
}
%end

%hook AWEMaskInfoModel // Disable Unsensitive Content
- (BOOL)showMask {
    if ([BHIManager disableUnsensitive]) {
        return 0;
    }
    return %orig;
}
- (void)setShowMask:(BOOL)arg1 {
    if ([BHIManager disableUnsensitive]) {
        %orig(0);
    }
    else {
        %orig;
    }
}
%end

%hook NSNotificationCenter // Disable screen capture and recording detection
- (void)addObserver:(id)observer selector:(SEL)selector name:(NSString *)name object:(id)object {
    if ([BHIManager disableScreenCaptureDetection]) {
        if ([name isEqualToString:@"UIApplicationUserDidTakeScreenshotNotification"] ||
            [name isEqualToString:@"UIScreenCapturedDidChangeNotification"]) {
            return;
        }
    }
    %orig;
}
- (id)addObserverForName:(id)name object:(id)object queue:(id)queue usingBlock:(id)block {
    if ([BHIManager disableScreenCaptureDetection]) {
        if ([name isEqualToString:@"UIApplicationUserDidTakeScreenshotNotification"] ||
            [name isEqualToString:@"UIScreenCapturedDidChangeNotification"]) {
            // Live stream (IESLive) and other components store returned tokens in an NSMutableArray.
            // Returning nil causes -[NSMutableArray addObject:nil] to crash immediately.
            // Passing an empty block returns a valid token safely while completely silencing the handler.
            return %orig(name, object, queue, ^(NSNotification * _Nonnull note) {
                // Screenshot / screen capture notification safely suppressed
            });
        }
    }
    return %orig;
}
%end

%hook UIScreen // Report screen as not captured/mirrored to prevent anti-recording blackouts
- (BOOL)isCaptured {
    if ([BHIManager disableScreenCaptureDetection]) {
        return NO;
    }
    return %orig;
}
%end

%hook AWEIMChatRoomScreenshotDetectionComponent // DM screenshot detection in chat rooms
- (void)userDidTakeScreenshot:(id)arg1 {
    if ([BHIManager disableScreenCaptureDetection]) {
        return;
    }
    %orig;
}
- (void)handleScreenshotNotification:(id)arg1 {
    if ([BHIManager disableScreenCaptureDetection]) {
        return;
    }
    %orig;
}
%end

%hook TTKScreenshotBizShareManager // Suppress "share this screenshot" popups
- (void)userDidTakeScreenshot:(id)arg1 {
    if ([BHIManager disableScreenCaptureDetection]) {
        return;
    }
    %orig;
}
- (void)showScreenshotPopupIfNeeded:(id)arg1 {
    if ([BHIManager disableScreenCaptureDetection]) {
        return;
    }
    %orig;
}
- (void)showScreenshotPopup:(id)arg1 {
    if ([BHIManager disableScreenCaptureDetection]) {
        return;
    }
    %orig;
}
%end

static inline BOOL bht_isEssentialAppEvent(NSString *event) {
    if (!event) return NO;
    NSString *e = [event lowercaseString];
    return [e containsString:@"live"] ||
           [e containsString:@"inbox"] ||
           [e containsString:@"notice"] ||
           [e containsString:@"follow"] ||
           [e containsString:@"feed"] ||
           [e containsString:@"room"] ||
           [e containsString:@"im_"];
}

%hook AppLog // Disable Telemetry & Analytics
+ (void)event:(NSString *)event params:(NSDictionary *)params {
    if ([BHIManager disableTelemetry] && !bht_isEssentialAppEvent(event)) {
        return;
    }
    %orig;
}
+ (void)eventV3:(NSString *)event params:(NSDictionary *)params {
    if ([BHIManager disableTelemetry] && !bht_isEssentialAppEvent(event)) {
        return;
    }
    %orig;
}
%end

%hook BDTracker // Disable Telemetry & Tracking
+ (void)event:(NSString *)event params:(NSDictionary *)params {
    if ([BHIManager disableTelemetry] && !bht_isEssentialAppEvent(event)) {
        return;
    }
    %orig;
}
+ (void)eventV3:(NSString *)event params:(NSDictionary *)params {
    if ([BHIManager disableTelemetry] && !bht_isEssentialAppEvent(event)) {
        return;
    }
    %orig;
}
+ (void)trackEvent:(NSString *)event params:(NSDictionary *)params {
    if ([BHIManager disableTelemetry] && !bht_isEssentialAppEvent(event)) {
        return;
    }
    %orig;
}
%end

%hook AWEIMMessageReadComponent // ghost mode: read receipts (feature #2)
// stops the "mark as read" sync to TikTok's servers; messages still appear read locally
- (void)p_markReadSyncToServerWithMessage:(id)arg1 {
    if ([BHIManager ghostReadReceipts]) {
        return;
    }
    %orig;
}
%end

%hook AWEIMMessageDataController // ghost mode: read receipts (belt-and-braces, same selector)
- (void)p_markReadSyncToServerWithMessage:(id)arg1 {
    if ([BHIManager ghostReadReceipts]) {
        return;
    }
    %orig;
}
%end

%hook TIMInputStatusManager // ghost mode: typing indicators (feature #2)
// blocks the input-status ("typing...") signal at the IM SDK layer
- (void)sendInputStatusWithConversationID:(id)arg1 inputStatus:(long long)arg2 {
    if ([BHIManager ghostTyping]) {
        return;
    }
    %orig;
}
%end

%hook AWEAwemeACLItem // remove default watermark
- (void)setWatermarkType:(NSUInteger)arg1 {
    if ([BHIManager removeWatermark]){
        %orig(1);
    }
    else { 
        %orig;
    }
    
}
- (NSUInteger)watermarkType {
    if ([BHIManager removeWatermark]){
        return 1;
    }
    return %orig;
}
%end

%hook UIButton // follow confirmation broken 
- (void)_onTouchUpInside {
    if ([BHIManager followConfirmation] && [self.currentTitle isEqualToString:@"Follow"]) {
        showConfirmation(^(void) {
            %orig;
        });
    } else {
        %orig;
    }
}
%end
%hook AWEPlayInteractionUserAvatarElement
- (void)onFollowViewClicked:(id)sender {
    if ([BHIManager followConfirmation]) {
        showConfirmation(^(void) {
            %orig;
        });
    } else {
        return %orig;
    }
}
%end

%hook TTKProfileBaseComponentModel // Fake Followers, Fake Following and FakeVerified.

- (NSDictionary *)bizData {
	if ([BHIManager fakeChangesEnabled]) {
		NSDictionary *originalData = %orig;
		NSMutableDictionary *modifiedData = [originalData mutableCopy];
		
		NSNumber *fakeFollowingCount = [self numberFromUserDefaultsForKey:@"following_count"];
		NSNumber *fakeFollowersCount = [self numberFromUserDefaultsForKey:@"follower_count"];
		
		if ([self.componentID isEqualToString:@"relation_info_follower"]) {
			modifiedData[@"follower_count"] = fakeFollowersCount ?: @0; 
		} else if ([self.componentID isEqualToString:@"relation_info_following"]) {
			modifiedData[@"following_count"] = fakeFollowingCount ?: @0; 
			modifiedData[@"formatted_number"] = [self formattedStringFromNumber:fakeFollowingCount ?: @0];
		} 
		return [modifiedData copy];
	}
	return %orig;
}

- (NSArray *)components {
	if ([BHIManager fakeVerified]) {
		NSArray *originalComponents = %orig;
		if ([self.componentID isEqualToString:@"user_account_base_info"]) {
			BOOL hasVerify = NO;
			for (TTKProfileBaseComponentModel *comp in originalComponents) {
				if ([comp.componentID isEqualToString:@"user_account_verify"] || [comp.name isEqualToString:@"user_account_verify"]) {
					hasVerify = YES;
					break;
				}
			}
			if (!hasVerify) {
				NSMutableArray *modifiedComponents = [originalComponents mutableCopy];
				TTKProfileBaseComponentModel *fakeVerify = [%c(TTKProfileBaseComponentModel) new];
				fakeVerify.componentID = @"user_account_verify";
				fakeVerify.name = @"user_account_verify";
				[modifiedComponents addObject:fakeVerify];
				return [modifiedComponents copy];
			}
		}
	}
	return %orig;
}

%new - (NSNumber *)numberFromUserDefaultsForKey:(NSString *)key {
    NSString *stringValue = [[NSUserDefaults standardUserDefaults] stringForKey:key];
    return (stringValue.length > 0) ? @([stringValue doubleValue]) : @0; 
}

%new - (NSString *)formattedStringFromNumber:(NSNumber *)number {
    if (!number) return @"0"; 

    double value = [number doubleValue];
    if (value == 0) return @"0"; 

    NSString *formattedString;
    if (value >= 1e9) {
        formattedString = [NSString stringWithFormat:@"%.1fB", value / 1e9];
    } else if (value >= 1e6) {
        formattedString = [NSString stringWithFormat:@"%.1fM", value / 1e6];
    } else if (value >= 1e3) {
        formattedString = [NSString stringWithFormat:@"%.1fk", value / 1e3];
    } else {
        formattedString = [NSString stringWithFormat:@"%.0f", value];
    }

    return formattedString;
}

%end

%hook AWEPlayInteractionLikeElement
- (void)buttonClicked {
    if ([BHIManager likeConfirmation]) {
        id model = nil;
        @try {
            if ([self respondsToSelector:@selector(model)]) {
                model = [self valueForKey:@"model"];
            } else if ([self respondsToSelector:@selector(awemeModel)]) {
                model = [self valueForKey:@"awemeModel"];
            } else if ([self respondsToSelector:@selector(context)]) {
                id ctx = [self valueForKey:@"context"];
                if ([ctx respondsToSelector:@selector(model)]) {
                    model = [ctx valueForKey:@"model"];
                } else if ([ctx respondsToSelector:@selector(awemeModel)]) {
                    model = [ctx valueForKey:@"awemeModel"];
                }
            }
        } @catch (__unused NSException *e) {}

        BOOL isLiked = NO;
        if (model) {
            @try {
                if ([model respondsToSelector:@selector(userDigged)]) {
                    isLiked = [[model valueForKey:@"userDigged"] boolValue];
                } else if ([model respondsToSelector:@selector(isUserDigged)]) {
                    isLiked = [[model valueForKey:@"isUserDigged"] boolValue];
                }
            } @catch (__unused NSException *e) {}
        }

        if (!isLiked && !sIsConfirmingLike) {
            showLikeConfirmation(^{
                %orig;
            });
            return;
        }
    }
    %orig;
}
%end

%hook AWEFeedVideoButton // like feed confirmation fallback
- (void)_onTouchUpInside {
    if ([BHIManager likeConfirmation]) {
        showLikeConfirmation(^{
            %orig;
        });
    } else {
        %orig;
    }
}
%end
%hook AWECommentPanelCell // like/dislike comment confirmation
- (void)onLikeAction:(id)arg1 {
    if ([BHIManager likeCommentConfirmation]) {
        showConfirmation(^(void) {
            %orig;
        });
    } else {
        return %orig;
    }
}
- (void)onDislikeAction:(id)arg1 {
    if ([BHIManager dislikeCommentConfirmation]) {
        showConfirmation(^(void) {
            %orig;
        });
    } else {
        return %orig;
    }
}
%end

%hook AWEUserModel // follower, following Count fake and fake verification
- (BOOL)isVerify {
    if ([BHIManager fakeVerified]) {
        return YES;
    }
    return %orig;
}
- (NSString *)customVerify {
    if ([BHIManager fakeVerified]) {
        NSString *orig = %orig;
        if (orig.length > 0) return orig;
        return @"Verified";
    }
    return %orig;
}
- (NSNumber *)followerCount {
    if ([BHIManager fakeChangesEnabled]) {
        NSString *fakeCountString = [[NSUserDefaults standardUserDefaults] stringForKey:@"follower_count"];
        if (!(fakeCountString.length == 0)) {
            NSInteger fakeCount = [fakeCountString integerValue];
            return [NSNumber numberWithInt:fakeCount];
        }

        return %orig;
    }

    return %orig;
}
- (NSNumber *)followingCount {
    if ([BHIManager fakeChangesEnabled]) {
        NSString *fakeCountString = [[NSUserDefaults standardUserDefaults] stringForKey:@"following_count"];
        if (!(fakeCountString.length == 0)) {
            NSInteger fakeCount = [fakeCountString integerValue];
            return [NSNumber numberWithInt:fakeCount];
        }

        return %orig;
    }

    return %orig;
}
%end

%hook AWETextInputController
- (NSUInteger)maxLength {
    if ([BHIManager extendedComment]) {
        return 500;
    }

    return %orig;
}
%end
%hook AWEPlayVideoPlayerController
- (void)containerDidFullyDisplayWithReason:(NSInteger)arg1 {
    if ([BHIManager rememberClearDisplay] && sIsClearDisplayActive) {
        UIViewController *c = [self container];
        if (c) {
            if ([c respondsToSelector:@selector(interactionController)]) {
                id interaction = [(id)c interactionController];
                if ([interaction respondsToSelector:@selector(hideAllElements:exceptArray:)]) {
                    [interaction hideAllElements:YES exceptArray:nil];
                }
                if ([interaction respondsToSelector:@selector(setPureMode:animateDuration:)]) {
                    [interaction setPureMode:YES animateDuration:0];
                }
            }
            if (!sIsHandlingClearDisplay) {
                sIsHandlingClearDisplay = YES;
                if ([c respondsToSelector:@selector(setPureMode:animated:)]) {
                    [(id)c setPureMode:YES animated:NO];
                } else if ([c respondsToSelector:@selector(setPureMode:animation:)]) {
                    [(id)c setPureMode:YES animation:NO];
                }
                sIsHandlingClearDisplay = NO;
            }
        }
    }
    if ([[[self container] parentViewController] isKindOfClass:%c(AWENewFeedTableViewController)] && [BHIManager skipRecommendations]) {
        AWENewFeedTableViewController *rootVC = [[self container] parentViewController];
        AWEAwemeModel *currentModel = [rootVC currentAweme];
        if ([currentModel isUserRecommendBigCard]) {
            [rootVC scrollToNextVideo];
        }
    }else {
        %orig;
    }
}
%end
%hook AWEProfileEditTextViewController
- (NSInteger)maxTextLength {
    if ([BHIManager extendedBio]) {
        return 222;
    }

    return %orig;
}
%end
%hook AWEPlayInteractionAuthorView
%new - (NSString *)emojiForCountryCode:(NSString *)countryCode {
    return bht_emojiForCountryCode(countryCode);
}

- (void)layoutSubviews {
    %orig;
    UIView *oldTag = [self viewWithTag:666];
    if (oldTag) {
        [oldTag removeFromSuperview];
    }
}
%end
// 46.5.0: TIKTOKProfileHeaderView was removed by TikTok (profile header is now built by the
// TTKProfileHeaderAdaptor / TTKProfileHeaderViewComponent family). The copy profile
// information feature moved to the TTKProfileRootView hook near the top of this file.

%hook AWELiveFeedEntranceView
- (void)switchStateWithTapped:(BOOL)arg1 {
    if (![BHIManager liveActionEnabled] || [BHIManager selectedLiveAction] == 0) {
        %orig;
    } else if ([BHIManager liveActionEnabled] && [[BHIManager selectedLiveAction] intValue] == 1) {
        UIViewController *top = topMostController();
        ViewController *vc = [[ViewController alloc] init];
        UINavigationController *BHTikTokSettings = [[UINavigationController alloc] initWithRootViewController:vc];
        if (@available(iOS 13.0, *)) {
            if (top.view.window.traitCollection.userInterfaceStyle) {
                BHTikTokSettings.overrideUserInterfaceStyle = top.view.window.traitCollection.userInterfaceStyle;
            }
        }
        [top presentViewController:BHTikTokSettings animated:true completion:nil];
    } 
    else {
        %orig;
    }

}
%end

static NSURL *getDownloadURLForPhoto(AWEPhotoAlbumPhoto *photo) {
    if (!photo) return nil;
    AWEURLModel *urlModel = nil;
    @try {
        if ([photo respondsToSelector:@selector(originPhotoURL)]) {
            urlModel = [photo originPhotoURL];
        }
        if (!urlModel && [photo respondsToSelector:@selector(watermarkPhotoURL)]) {
            urlModel = [photo valueForKey:@"watermarkPhotoURL"];
        }
        if (!urlModel && [photo respondsToSelector:@selector(downloadPhotoURL)]) {
            urlModel = [photo valueForKey:@"downloadPhotoURL"];
        }
        if (!urlModel && [photo respondsToSelector:@selector(displayPhotoURL)]) {
            urlModel = [photo valueForKey:@"displayPhotoURL"];
        }
        if (!urlModel && [photo respondsToSelector:@selector(photoURL)]) {
            urlModel = [photo valueForKey:@"photoURL"];
        }
    } @catch (__unused NSException *e) {}

    if (urlModel) {
        NSURL *u = [urlModel bestURLtoDownload];
        if (u) return u;
        if ([urlModel respondsToSelector:@selector(recommendUrl)] && [urlModel recommendUrl]) {
            return [urlModel recommendUrl];
        }
        if (urlModel.originURLList.count > 0) {
            return [NSURL URLWithString:urlModel.originURLList.firstObject];
        }
        if (urlModel.urlList.count > 0) {
            return [NSURL URLWithString:urlModel.urlList.firstObject];
        }
    }
    return nil;
}

static NSString *getDownloadFormatForPhoto(AWEPhotoAlbumPhoto *photo) {
    if (!photo) return @"jpeg";
    AWEURLModel *urlModel = nil;
    @try {
        if ([photo respondsToSelector:@selector(originPhotoURL)]) {
            urlModel = [photo originPhotoURL];
        }
    } @catch (__unused NSException *e) {}
    if (urlModel) {
        NSString *fmt = [urlModel bestURLtoDownloadFormat];
        NSArray *imageExts = @[@"png", @"jpg", @"jpeg", @"gif", @"tiff", @"bmp", @"heif", @"heic", @"webp"];
        if (fmt && [imageExts containsObject:[fmt lowercaseString]]) {
            return fmt;
        }
    }
    return @"jpeg";
}

static void restoreCurrentVideoFromClearDisplay(void) {
    if (sIsHandlingClearDisplay) return;
    sIsHandlingClearDisplay = YES;
    sIsClearDisplayActive = NO;
    if (sCurrentActiveCell) {
        if ([sCurrentActiveCell respondsToSelector:@selector(setElementsHidden:)]) {
            [sCurrentActiveCell setElementsHidden:NO];
        }
        if ([sCurrentActiveCell respondsToSelector:@selector(applyClearDisplayMode:)]) {
            [sCurrentActiveCell applyClearDisplayMode:NO];
        }
        if ([sCurrentActiveCell respondsToSelector:@selector(viewWithTag:)]) {
            UIView *btn = [sCurrentActiveCell viewWithTag:997];
            if (btn) {
                btn.hidden = NO;
                btn.alpha = 1.0;
            }
        }
    }
    sIsHandlingClearDisplay = NO;
}

%hook AWEFeedViewTemplateCell
%property (nonatomic, strong) JGProgressHUD *hud;
%property(nonatomic, assign) BOOL elementsHidden;
%property (nonatomic, retain) NSString *fileextension;
%property (nonatomic, retain) UIProgressView *progressView;
- (void)configWithModel:(id)model {
    %orig;
    sCurrentActiveCell = self;
    if ([BHIManager resumeVideoPlayback] && self.viewController && [self.viewController isKindOfClass:%c(AWEAwemeBaseViewController)]) {
        bht_prepareDefaultSeekTimeForVC((AWEAwemeBaseViewController *)self.viewController);
    }
    if ([BHIManager rememberClearDisplay] && sIsClearDisplayActive) {
        self.elementsHidden = YES;
        [self applyClearDisplayMode:YES];
    } else {
        self.elementsHidden = NO;
    }
    if ([BHIManager downloadButton]) {
        [self addBHTikTokMenuButton];
    }
    bht_refreshAuthorLabelInCell(self);
}
- (void)configureWithModel:(id)model {
    %orig;
    sCurrentActiveCell = self;
    if ([BHIManager resumeVideoPlayback] && self.viewController && [self.viewController isKindOfClass:%c(AWEAwemeBaseViewController)]) {
        bht_prepareDefaultSeekTimeForVC((AWEAwemeBaseViewController *)self.viewController);
    }
    if ([BHIManager rememberClearDisplay] && sIsClearDisplayActive) {
        self.elementsHidden = YES;
        [self applyClearDisplayMode:YES];
    } else {
        self.elementsHidden = NO;
    }
    if ([BHIManager downloadButton]) {
        [self addBHTikTokMenuButton];
    }
    bht_refreshAuthorLabelInCell(self);
}
- (void)layoutSubviews {
    %orig;
    if ([BHIManager downloadButton]) {
        [self addBHTikTokMenuButton];
    } else {
        UIView *mirror = [self viewWithTag:996];
        if (mirror) [mirror removeFromSuperview];
        UIView *btn = [self viewWithTag:997];
        if (btn) [btn removeFromSuperview];
    }
    if ([BHIManager rememberClearDisplay] && sIsClearDisplayActive) {
        UIView *btn = [self viewWithTag:997];
        if (btn) {
            btn.hidden = YES;
            btn.alpha = 0.0;
        }
    }
}
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *btn = [self viewWithTag:997];
    if (btn && !btn.hidden && btn.alpha > 0.05 && btn.userInteractionEnabled) {
        CGPoint pInBtn = [self convertPoint:point toView:btn];
        if ([btn pointInside:pInBtn withEvent:event]) {
            return btn;
        }
    }
    return %orig;
}
%new - (void)showBHTikTokDownloadActionSheet {
    AWEAwemeBaseViewController *rootVC = self.viewController;
    if (!rootVC) {
        UIResponder *r = self;
        while (r) {
            if ([r isKindOfClass:%c(AWEAwemeBaseViewController)]) {
                rootVC = (AWEAwemeBaseViewController *)r;
                break;
            }
            r = [r nextResponder];
        }
    }
    if (!rootVC) return;

    UIAlertController *alert = [UIAlertController alertControllerWithTitle:[BHIManager isTurkish] ? @"TweakiTok Menüsü" : @"TweakiTok Menu" message:nil preferredStyle:UIAlertControllerStyleActionSheet];

    if ([BHIManager hideElementButton]) {
        NSString *cleanTitle = self.elementsHidden ? ([BHIManager isTurkish] ? @"Ekranı Göster" : @"Show Elements") : ([BHIManager isTurkish] ? @"Ekranı Temizle" : @"Clean Screen");
        [alert addAction:[UIAlertAction actionWithTitle:cleanTitle style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self toggleBHTikTokHideElements];
        }]];
    }

    if ([rootVC isKindOfClass:%c(AWEFeedCellViewController)]) {
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Download Video" tr:@"Videoyu İndir"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self downloadVideo:rootVC];
        }]];
        if ([BHIManager downloadCoverImage]) {
            [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Download Cover Image" tr:@"Kapak Resmini İndir"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
                [self downloadCoverImage:rootVC];
            }]];
        }

        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Download Music" tr:@"Müziği İndir"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self downloadMusic:rootVC];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Copy Video link" tr:@"Video Bağlantısını Kopyala"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self copyVideo:rootVC];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Copy Music link" tr:@"Müzik Bağlantısını Kopyala"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self copyMusic:rootVC];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Copy Decription" tr:@"Açıklamayı Kopyala"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self copyDecription:rootVC];
        }]];
    } else if ([rootVC isKindOfClass:%c(TTKPhotoAlbumDetailCellController)] || [rootVC isKindOfClass:%c(TTKPhotoAlbumFeedCellController)]) {
        NSInteger currentPhotoIdx = 0;
        @try {
            AWEPlayPhotoAlbumViewController *pac = [rootVC valueForKey:@"_photoAlbumController"];
            if (pac) {
                NSIndexPath *ip = [pac currentIndexPath];
                if (ip) currentPhotoIdx = ip.row;
            }
        } @catch (__unused NSException *e) {}
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Download Current Photo" tr:@"Mevcut Fotoğrafı İndir"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [(id)self downloadPhotos:(id)rootVC photoIndex:(unsigned long)currentPhotoIdx];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Download All Photos" tr:@"Tüm Fotoğrafları İndir"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [(id)self downloadPhotos:(id)rootVC];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Download Music" tr:@"Müziği İndir"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self downloadMusic:rootVC];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Copy Video link" tr:@"Video Bağlantısını Kopyala"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self copyVideo:rootVC];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Copy Music link" tr:@"Müzik Bağlantısını Kopyala"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self copyMusic:rootVC];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Copy Decription" tr:@"Açıklamayı Kopyala"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self copyDecription:rootVC];
        }]];
    } else {
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Download Video" tr:@"Videoyu İndir"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self downloadVideo:rootVC];
        }]];
        if ([BHIManager downloadCoverImage]) {
            [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Download Cover Image" tr:@"Kapak Resmini İndir"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
                [self downloadCoverImage:rootVC];
            }]];
        }

        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Download Music" tr:@"Müziği İndir"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self downloadMusic:rootVC];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Copy Video link" tr:@"Video Bağlantısını Kopyala"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self copyVideo:rootVC];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Copy Music link" tr:@"Müzik Bağlantısını Kopyala"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self copyMusic:rootVC];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Copy Decription" tr:@"Açıklamayı Kopyala"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self copyDecription:rootVC];
        }]];
    }

    [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Cancel" tr:@"İptal"] style:UIAlertActionStyleCancel handler:nil]];

    UIViewController *top = topMostController();
    if (alert.popoverPresentationController) {
        alert.popoverPresentationController.sourceView = top.view;
        alert.popoverPresentationController.sourceRect = CGRectMake(top.view.bounds.size.width / 2.0, top.view.bounds.size.height / 2.0, 1.0, 1.0);
    }
    [top presentViewController:alert animated:YES completion:nil];
}
%new - (void)toggleBHTikTokHideElements {
    AWEAwemeBaseViewController *rootVC = self.viewController;
    if ([rootVC.interactionController isKindOfClass:%c(TTKFeedInteractionLegacyMainContainerElement)]) {
        if (self.elementsHidden) {
            self.elementsHidden = false;
            restoreCurrentVideoFromClearDisplay();
        } else {
            self.elementsHidden = true;
            sIsClearDisplayActive = YES;
            [self applyClearDisplayMode:YES];
        }
    }
}
%new - (void)applyClearDisplayMode:(BOOL)clear {
    if (sIsHandlingClearDisplay) {
        UIView *btn = [self viewWithTag:997];
        if (btn) {
            btn.hidden = clear;
            btn.alpha = clear ? 0.0 : 1.0;
        }
        return;
    }
    sIsHandlingClearDisplay = YES;
    AWEAwemeBaseViewController *rootVC = self.viewController;
    if (!rootVC) {
        UIResponder *r = self;
        while (r) {
            if ([r isKindOfClass:%c(AWEAwemeBaseViewController)]) {
                rootVC = (AWEAwemeBaseViewController *)r;
                break;
            }
            r = [r nextResponder];
        }
    }
    if (rootVC) {
        if ([rootVC respondsToSelector:@selector(interactionController)]) {
            id interaction = [rootVC interactionController];
            if ([interaction respondsToSelector:@selector(hideAllElements:exceptArray:)]) {
                [interaction hideAllElements:clear exceptArray:nil];
            }
            if ([interaction respondsToSelector:@selector(setPureMode:animateDuration:)]) {
                [interaction setPureMode:clear animateDuration:(clear ? 0.0 : 0.25)];
            }
        }
        if ([rootVC respondsToSelector:@selector(setPureMode:animated:)]) {
            [rootVC setPureMode:clear animated:YES];
        } else if ([rootVC respondsToSelector:@selector(setPureMode:animation:)]) {
            [rootVC setPureMode:clear animation:YES];
        }
    }
    UIView *btn = [self viewWithTag:997];
    if (btn) {
        btn.hidden = clear;
        btn.alpha = clear ? 0.0 : 1.0;
    }
    sIsHandlingClearDisplay = NO;
}
%new - (UIView *)bhtFindAvatarView:(UIView *)parent {
    if (!parent) return nil;
    if ([parent isKindOfClass:%c(AWEPlayInteractionUserAvatarView)]) {
        return parent;
    }
    for (UIView *sub in parent.subviews) {
        UIView *found = [self bhtFindAvatarView:sub];
        if (found) return found;
    }
    return nil;
}
%new - (void)setupBHTikTokMenu:(UIButton *)sender {
    if (!sender) return;
    BOOL tr = [BHIManager isTurkish];
    AWEAwemeBaseViewController *rootVC = self.viewController;
    if (!rootVC) {
        UIResponder *r = self;
        while (r) {
            if ([r isKindOfClass:%c(AWEAwemeBaseViewController)]) {
                rootVC = (AWEAwemeBaseViewController *)r;
                break;
            }
            r = [r nextResponder];
        }
    }
    if (!rootVC) return;

    NSMutableArray *menuActions = [NSMutableArray array];

    if ([BHIManager hideElementButton]) {
        NSString *cleanTitle = self.elementsHidden ? (tr ? @"Ekranı Göster" : @"Show Elements") : (tr ? @"Ekranı Temizle" : @"Clean Screen");
        UIImage *cleanIcon = [UIImage systemImageNamed:self.elementsHidden ? @"eye" : @"eye.slash"];
        UIAction *cleanAction = [UIAction actionWithTitle:cleanTitle image:cleanIcon identifier:nil handler:^(__kindof UIAction * _Nonnull action) {
            [self toggleBHTikTokHideElements];
            [self setupBHTikTokMenu:sender];
        }];
        [menuActions addObject:cleanAction];
    }

    if ([rootVC isKindOfClass:%c(TTKPhotoAlbumDetailCellController)] || [rootVC isKindOfClass:%c(TTKPhotoAlbumFeedCellController)]) {
        UIAction *dlCurrentPhotoAction = [UIAction actionWithTitle:tr ? @"Mevcut Fotoğrafı İndir" : @"Download Current Photo" image:[UIImage systemImageNamed:@"photo"] identifier:nil handler:^(__kindof UIAction * _Nonnull action) {
            NSInteger idx = 0;
            @try {
                AWEPlayPhotoAlbumViewController *pac = [rootVC valueForKey:@"_photoAlbumController"];
                if (pac) {
                    NSIndexPath *ip = [pac currentIndexPath];
                    if (ip) idx = ip.row;
                }
            } @catch (__unused NSException *e) {}
            [(id)self downloadPhotos:(id)rootVC photoIndex:(unsigned long)idx];
        }];
        [menuActions addObject:dlCurrentPhotoAction];
        UIAction *allPhotosAction = [UIAction actionWithTitle:tr ? @"Tüm Fotoğrafları İndir" : @"Download All Photos" image:[UIImage systemImageNamed:@"photo.on.rectangle"] identifier:nil handler:^(__kindof UIAction * _Nonnull action) {
            [(id)self downloadPhotos:(id)rootVC];
        }];
        [menuActions addObject:allPhotosAction];
    } else {
        UIAction *dlVideoAction = [UIAction actionWithTitle:tr ? @"Videoyu İndir" : @"Download Video" image:[UIImage systemImageNamed:@"film"] identifier:nil handler:^(__kindof UIAction * _Nonnull action) {
            [self downloadVideo:rootVC];
        }];
        [menuActions addObject:dlVideoAction];
        if ([BHIManager downloadCoverImage]) {
            UIAction *dlCoverAction = [UIAction actionWithTitle:tr ? @"Kapak Resmini İndir" : @"Download Cover Image" image:[UIImage systemImageNamed:@"photo"] identifier:nil handler:^(__kindof UIAction * _Nonnull action) {
                [self downloadCoverImage:rootVC];
            }];
            [menuActions addObject:dlCoverAction];
        }
    }

    UIAction *dlMusicAction = [UIAction actionWithTitle:tr ? @"Müziği İndir" : @"Download Music" image:[UIImage systemImageNamed:@"music.note"] identifier:nil handler:^(__kindof UIAction * _Nonnull action) {
        [self downloadMusic:rootVC];
    }];
    [menuActions addObject:dlMusicAction];

    UIAction *copyVideoAction = [UIAction actionWithTitle:tr ? @"Video Bağlantısını Kopyala" : @"Copy Video link" image:[UIImage systemImageNamed:@"link"] identifier:nil handler:^(__kindof UIAction * _Nonnull action) {
        [self copyVideo:rootVC];
    }];
    UIAction *copyMusicAction = [UIAction actionWithTitle:tr ? @"Müzik Bağlantısını Kopyala" : @"Copy Music link" image:[UIImage systemImageNamed:@"link"] identifier:nil handler:^(__kindof UIAction * _Nonnull action) {
        [self copyMusic:rootVC];
    }];
    UIAction *copyDescAction = [UIAction actionWithTitle:tr ? @"Açıklamayı Kopyala" : @"Copy Description" image:[UIImage systemImageNamed:@"note.text"] identifier:nil handler:^(__kindof UIAction * _Nonnull action) {
        [self copyDecription:rootVC];
    }];

    UIMenu *copyMenu = [UIMenu menuWithTitle:tr ? @"Kopyalama Seçenekleri" : @"Copy Menu" image:[UIImage systemImageNamed:@"doc.on.doc"] identifier:nil options:0 children:@[copyVideoAction, copyMusicAction, copyDescAction]];
    [menuActions addObject:copyMenu];

    UIMenu *mainMenu = [UIMenu menuWithTitle:tr ? @"TweakiTok Menüsü" : @"TweakiTok Menu" children:menuActions];
    [sender setMenu:mainMenu];
    sender.showsMenuAsPrimaryAction = YES;
}
%new - (void)bhtMenuButtonHandler:(UIButton *)sender {
    if (@available(iOS 14.0, *)) {
        [self setupBHTikTokMenu:sender];
    }
    [self showBHTikTokDownloadActionSheet];
}
%new - (void)addBHTikTokMenuButton {
    UIView *oldMirror = [self viewWithTag:996];
    if (oldMirror) [oldMirror removeFromSuperview];

    if (![BHIManager downloadButton]) {
        UIView *old = [self viewWithTag:997];
        if (old) [old removeFromSuperview];
        return;
    }

    UIImageSymbolConfiguration *config = [UIImageSymbolConfiguration configurationWithPointSize:25 weight:UIImageSymbolWeightRegular];
    UIImage *icon = [UIImage systemImageNamed:@"ellipsis.circle" withConfiguration:config];
    if (!icon) icon = [UIImage systemImageNamed:@"ellipsis.circle"];

    BHTMenuButton *menuButton = (BHTMenuButton *)[self viewWithTag:997];
    if (!menuButton) {
        menuButton = [BHTMenuButton buttonWithType:UIButtonTypeCustom];
        menuButton.tag = 997;
        menuButton.tintColor = [UIColor whiteColor];
        menuButton.adjustsImageWhenHighlighted = NO;

        [menuButton setImage:icon forState:UIControlStateNormal];

        menuButton.layer.shadowColor = [UIColor blackColor].CGColor;
        menuButton.layer.shadowOffset = CGSizeMake(0, 1);
        menuButton.layer.shadowOpacity = 0.6f;
        menuButton.layer.shadowRadius = 2.0f;

        [menuButton addTarget:self action:@selector(bhtMenuButtonHandler:) forControlEvents:UIControlEventTouchUpInside];
    } else {
        [menuButton setImage:icon forState:UIControlStateNormal];
    }

    UIView *avatarView = [self bhtFindAvatarView:self];
    CGFloat btnW = 40.0;
    CGFloat btnH = 40.0;

    if (avatarView && (avatarView.window || avatarView.bounds.size.width > 0)) {
        CGRect avatarRect = [avatarView convertRect:avatarView.bounds toView:self];
        CGFloat btnX = CGRectGetMidX(avatarRect) - (btnW / 2.0);
        CGFloat btnY = avatarRect.origin.y - btnH + 6.0;
        menuButton.frame = CGRectMake(btnX, btnY, btnW, btnH);
    } else {
        CGFloat screenW = self.bounds.size.width > 0 ? self.bounds.size.width : [UIScreen mainScreen].bounds.size.width;
        CGFloat screenH = self.bounds.size.height > 0 ? self.bounds.size.height : [UIScreen mainScreen].bounds.size.height;
        CGFloat btnX = screenW - btnW - 14.0;
        CGFloat btnY = (screenH * 0.44) - btnH + 16.0;
        menuButton.frame = CGRectMake(btnX, btnY, btnW, btnH);
    }

    if (menuButton.superview != self) {
        [menuButton removeFromSuperview];
        [self addSubview:menuButton];
    }
    [self bringSubviewToFront:menuButton];

    [self setupBHTikTokMenu:menuButton];
    menuButton.hidden = self.elementsHidden;
    menuButton.alpha = self.elementsHidden ? 0.0 : 1.0;
}
%new - (void)downloadHDVideo:(AWEAwemeBaseViewController *)rootVC {
    NSString *as = rootVC.model.itemID;
    NSURL *downloadableURL = [NSURL URLWithString:[NSString stringWithFormat:@"https://tikwm.com/video/media/hdplay/%@.mp4", as]];
    self.fileextension = [rootVC.model.video.playURL bestURLtoDownloadFormat];
    if (downloadableURL) {
        BHDownload *dwManager = [[BHDownload alloc] init];
        [dwManager downloadFileWithURL:downloadableURL];
        [dwManager setDelegate:self];
        self.hud = [JGProgressHUD progressHUDWithStyle:JGProgressHUDStyleDark];
        self.hud.textLabel.text = [BHIManager localizedString:@"Downloading" tr:@"İndiriliyor"];
        [self.hud showInView:topMostController().view];
    }
}
%new - (void)downloadCoverImage:(AWEAwemeBaseViewController *)rootVC {
    AWEAwemeModel *model = rootVC.model;
    AWEURLModel *coverURLModel = model.video.originCover ?: (model.video.coverURL ?: model.video.dynamicCover);
    NSURL *downloadableURL = [coverURLModel bestURLtoDownload];
    if (!downloadableURL && coverURLModel.originURLList.count > 0) {
        downloadableURL = [NSURL URLWithString:coverURLModel.originURLList.firstObject];
    }
    if (!downloadableURL && coverURLModel.urlList.count > 0) {
        downloadableURL = [NSURL URLWithString:coverURLModel.urlList.firstObject];
    }

    if (!downloadableURL) {
        NSString *title = [BHIManager isTurkish] ? @"TweakiTok, Selam" : @"TweakiTok, Hi";
        NSString *desc = [BHIManager isTurkish] ? @"Kapak resmi bağlantısı bulunamadı." : @"Could not obtain cover image download URL.";
        NSString *ok = [BHIManager isTurkish] ? @"Tamam" : @"OK";
        [%c(AWEUIAlertView) showAlertWithTitle:title description:desc image:nil actionButtonTitle:ok cancelButtonTitle:nil actionBlock:nil cancelBlock:nil];
        return;
    }

    self.fileextension = [coverURLModel bestURLtoDownloadFormat] ?: @"jpeg";
    if ([self.fileextension isEqualToString:@"mp4"] || [self.fileextension isEqualToString:@"mp3"]) {
        self.fileextension = @"jpeg";
    }

    BHDownload *dwManager = [[BHDownload alloc] init];
    [dwManager downloadFileWithURL:downloadableURL];
    [dwManager setDelegate:self];
    self.hud = [JGProgressHUD progressHUDWithStyle:JGProgressHUDStyleDark];
    self.hud.textLabel.text = [BHIManager localizedString:@"Downloading" tr:@"İndiriliyor"];
    [self.hud showInView:topMostController().view];
}
%new - (void)downloadVideo:(AWEAwemeBaseViewController *)rootVC {
    NSString *as = rootVC.model.itemID;
    NSURL *downloadableURL = [rootVC.model.video.playURL bestURLtoDownload];
    self.fileextension = [rootVC.model.video.playURL bestURLtoDownloadFormat];
    if (downloadableURL) {
        BHDownload *dwManager = [[BHDownload alloc] init];
        [dwManager downloadFileWithURL:downloadableURL];
        [dwManager setDelegate:self];
        self.hud = [JGProgressHUD progressHUDWithStyle:JGProgressHUDStyleDark];
        self.hud.textLabel.text = [BHIManager localizedString:@"Downloading" tr:@"İndiriliyor"];
        [self.hud showInView:topMostController().view];
    }
}
%new - (void)downloadPhotos:(TTKPhotoAlbumDetailCellController *)rootVC photoIndex:(unsigned long)index {
    NSArray <AWEPhotoAlbumPhoto *> *photos = rootVC.model.photoAlbum.photos;
    if (index >= photos.count) return;
    AWEPhotoAlbumPhoto *currentPhoto = [photos objectAtIndex:index];

    NSURL *downloadableURL = getDownloadURLForPhoto(currentPhoto);
    self.fileextension = getDownloadFormatForPhoto(currentPhoto);
    if (downloadableURL) {
        BHDownload *dwManager = [[BHDownload alloc] init];
        [dwManager downloadFileWithURL:downloadableURL];
        [dwManager setDelegate:self];
        self.hud = [JGProgressHUD progressHUDWithStyle:JGProgressHUDStyleDark];
        self.hud.textLabel.text = [BHIManager localizedString:@"Downloading" tr:@"İndiriliyor"];
        [self.hud showInView:topMostController().view];
    }
}
%new - (void)downloadPhotos:(TTKPhotoAlbumDetailCellController *)rootVC {
    NSArray <AWEPhotoAlbumPhoto *> *photos = rootVC.model.photoAlbum.photos;
    unsigned long photosCount = [photos count];
    NSMutableArray *downloadableURLs = [NSMutableArray array];
    for (int i = 0; i < photosCount; i++) {
        AWEPhotoAlbumPhoto *currentPhoto = [photos objectAtIndex:i];
        NSURL *url = getDownloadURLForPhoto(currentPhoto);
        if (url) {
            [downloadableURLs addObject:url];
        }
    }
    self.fileextension = getDownloadFormatForPhoto(photos.firstObject);
    if (downloadableURLs.count > 0) {
        BHMultipleDownload *dwManager = [[BHMultipleDownload alloc] init];
        [dwManager downloadFiles:downloadableURLs];
        [dwManager setDelegate:self];
        self.hud = [JGProgressHUD progressHUDWithStyle:JGProgressHUDStyleDark];
        self.hud.textLabel.text = [BHIManager localizedString:@"Downloading" tr:@"İndiriliyor"];
        [self.hud showInView:topMostController().view];
    }
}
%new - (void)downloadMusic:(AWEAwemeBaseViewController *)rootVC {
    NSURL *downloadableURL = [((AWEMusicModel *)rootVC.model.music).playURL bestURLtoDownload];
    self.fileextension = [((AWEMusicModel *)rootVC.model.music).playURL bestURLtoDownloadFormat];
    if (downloadableURL) {
        BHDownload *dwManager = [[BHDownload alloc] init];
        [dwManager downloadFileWithURL:downloadableURL];
        [dwManager setDelegate:self];
        self.hud = [JGProgressHUD progressHUDWithStyle:JGProgressHUDStyleDark];
        self.hud.textLabel.text = [BHIManager localizedString:@"Downloading" tr:@"İndiriliyor"];
        [self.hud showInView:topMostController().view];
    }
}
%new - (void)copyMusic:(AWEAwemeBaseViewController *)rootVC {
    NSURL *downloadableURL = [((AWEMusicModel *)rootVC.model.music).playURL bestURLtoDownload];
    if (downloadableURL) {
        UIPasteboard *pasteboard = [UIPasteboard generalPasteboard];
        pasteboard.string = [downloadableURL absoluteString];
    } else {
        NSString *title = [BHIManager localizedString:@"TweakiTok, Hi" tr:@"TweakiTok, Selam"];
        NSString *desc = [BHIManager localizedString:@"Could not copy music link." tr:@"Müzik bağlantısı kopyalanamadı."];
        NSString *ok = [BHIManager localizedString:@"OK" tr:@"Tamam"];
        [%c(AWEUIAlertView) showAlertWithTitle:title description:desc image:nil actionButtonTitle:ok cancelButtonTitle:nil actionBlock:nil cancelBlock:nil];
    }
}
%new - (void)copyVideo:(AWEAwemeBaseViewController *)rootVC {
    NSURL *downloadableURL = [rootVC.model.video.playURL bestURLtoDownload];
    if (downloadableURL) {
        UIPasteboard *pasteboard = [UIPasteboard generalPasteboard];
        pasteboard.string = [downloadableURL absoluteString];
    } else {
        NSString *title = [BHIManager localizedString:@"TweakiTok, Hi" tr:@"TweakiTok, Selam"];
        NSString *desc = [BHIManager localizedString:@"Could not copy video link." tr:@"Video bağlantısı kopyalanamadı."];
        NSString *ok = [BHIManager localizedString:@"OK" tr:@"Tamam"];
        [%c(AWEUIAlertView) showAlertWithTitle:title description:desc image:nil actionButtonTitle:ok cancelButtonTitle:nil actionBlock:nil cancelBlock:nil];
    }
}
%new - (void)copyDecription:(AWEAwemeBaseViewController *)rootVC {
    NSString *video_description = nil;
    @try {
        video_description = [rootVC.model valueForKey:@"desc"];
    } @catch (__unused NSException *exception) {}
    if (video_description.length == 0) {
        video_description = rootVC.model.music_songName;
    }
    if (video_description.length > 0) {
        UIPasteboard *pasteboard = [UIPasteboard generalPasteboard];
        pasteboard.string = video_description;
    } else {
        NSString *title = [BHIManager localizedString:@"TweakiTok, Hi" tr:@"TweakiTok, Selam"];
        NSString *desc = [BHIManager localizedString:@"Could not copy description." tr:@"Açıklama kopyalanamadı."];
        NSString *ok = [BHIManager localizedString:@"OK" tr:@"Tamam"];
        [%c(AWEUIAlertView) showAlertWithTitle:title description:desc image:nil actionButtonTitle:ok cancelButtonTitle:nil actionBlock:nil cancelBlock:nil];
    }
}
%new - (void)downloaderProgress:(float)progress {
    self.hud.detailTextLabel.text = [BHIManager getDownloadingPersent:progress];
}
%new - (void)downloaderDidFinishDownloadingAllFiles:(NSMutableArray<NSURL *> *)downloadedFilePaths {
    [self.hud dismiss];
    if ([BHIManager shareSheet]) {
        [BHIManager showSaveVC:downloadedFilePaths];
    }
    else {
        for (NSURL *url in downloadedFilePaths) {
            NSData *d = [NSData dataWithContentsOfURL:url];
            UIImage *img = d ? [UIImage imageWithData:d] : nil;
            if (img) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil);
                });
            }
        }
        [PHPhotoLibrary requestAuthorization:^(PHAuthorizationStatus status) {
            if (status == PHAuthorizationStatusAuthorized || status == PHAuthorizationStatusLimited) {
                [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
                    for (NSURL *url in downloadedFilePaths) {
                        NSData *data = [NSData dataWithContentsOfURL:url];
                        UIImage *img = data ? [UIImage imageWithData:data] : nil;
                        NSData *jpegData = img ? UIImageJPEGRepresentation(img, 1.0) : data;
                        if (jpegData && jpegData.length > 0) {
                            PHAssetCreationRequest *req = [PHAssetCreationRequest creationRequestForAsset];
                            [req addResourceWithType:PHAssetResourceTypePhoto data:jpegData options:nil];
                        } else {
                            PHAssetResourceCreationOptions *options = [[PHAssetResourceCreationOptions alloc] init];
                            [[PHAssetCreationRequest creationRequestForAsset] addResourceWithType:PHAssetResourceTypePhoto fileURL:url options:options];
                        }
                    }
                } completionHandler:^(BOOL success, NSError * _Nullable error) {
                    dispatch_async(dispatch_get_main_queue(), ^{
                        Class toastCls = NSClassFromString(@"AWEToast");
                        if ([toastCls respondsToSelector:@selector(showSuccess:)]) {
                            [toastCls showSuccess:[BHIManager isTurkish] ? @"Tüm Fotoğraflar Kaydedildi" : @"All Photos Saved"];
                        }
                    });
                }];
            } else {
                dispatch_async(dispatch_get_main_queue(), ^{
                    Class toastCls = NSClassFromString(@"AWEToast");
                    if ([toastCls respondsToSelector:@selector(showSuccess:)]) {
                        [toastCls showSuccess:[BHIManager isTurkish] ? @"Tüm Fotoğraflar Kaydedildi" : @"All Photos Saved"];
                    }
                });
            }
        }];
    }
}
%new - (void)downloaderDidFailureWithError:(NSError *)error {
    if (error) {
        [self.hud dismiss];
    }
}
%new - (void)downloadProgress:(float)progress {
    self.hud.detailTextLabel.text = [BHIManager getDownloadingPersent:progress];
    self.hud.tapOutsideBlock = ^(JGProgressHUD * _Nonnull HUD) {
        self.hud.textLabel.text = [BHIManager localizedString:@"Backgrounding ✌️" tr:@"Arka plana alındı ✌️"];
        [self.hud dismissAfterDelay:0.4];
    };
}
%new - (void)downloadDidFinish:(NSURL *)filePath Filename:(NSString *)fileName {
    [self.hud dismiss];
    NSArray *audioExtensions = @[@"mp3", @"aac", @"wav", @"m4a", @"ogg", @"flac", @"aiff", @"wma"];
    if ([BHIManager shareSheet] || [audioExtensions containsObject:self.fileextension]) {
        [BHIManager showSaveVC:@[filePath]];
    }
    else {
        [BHIManager saveMedia:filePath fileExtension:self.fileextension ?: @"jpeg"];
    }
}
%new - (void)downloadDidFailureWithError:(NSError *)error {
    if (error) {
        [self.hud dismiss];
    }
}
%end
%hook AWEAwemeDetailTableViewCell
%property (nonatomic, strong) JGProgressHUD *hud;
%property(nonatomic, assign) BOOL elementsHidden;
%property (nonatomic, retain) UIProgressView *progressView;
%property (nonatomic, retain) NSString *fileextension;
- (void)configWithModel:(id)model {
    %orig;
    sCurrentActiveCell = self;
    if ([BHIManager resumeVideoPlayback] && self.viewController && [self.viewController isKindOfClass:%c(AWEAwemeBaseViewController)]) {
        bht_prepareDefaultSeekTimeForVC((AWEAwemeBaseViewController *)self.viewController);
    }
    if ([BHIManager rememberClearDisplay] && sIsClearDisplayActive) {
        self.elementsHidden = YES;
        [self applyClearDisplayMode:YES];
    } else {
        self.elementsHidden = NO;
    }
    if ([BHIManager downloadButton]) {
        [self addBHTikTokMenuButton];
    }
    bht_refreshAuthorLabelInCell(self);
}
- (void)configureWithModel:(id)model {
    %orig;
    sCurrentActiveCell = self;
    if ([BHIManager resumeVideoPlayback] && self.viewController && [self.viewController isKindOfClass:%c(AWEAwemeBaseViewController)]) {
        bht_prepareDefaultSeekTimeForVC((AWEAwemeBaseViewController *)self.viewController);
    }
    if ([BHIManager rememberClearDisplay] && sIsClearDisplayActive) {
        self.elementsHidden = YES;
        [self applyClearDisplayMode:YES];
    } else {
        self.elementsHidden = NO;
    }
    if ([BHIManager downloadButton]) {
        [self addBHTikTokMenuButton];
    }
    bht_refreshAuthorLabelInCell(self);
}
- (void)layoutSubviews {
    %orig;
    if ([BHIManager downloadButton]) {
        [self addBHTikTokMenuButton];
    } else {
        UIView *mirror = [self viewWithTag:996];
        if (mirror) [mirror removeFromSuperview];
        UIView *btn = [self viewWithTag:997];
        if (btn) [btn removeFromSuperview];
    }
    if ([BHIManager rememberClearDisplay] && sIsClearDisplayActive) {
        UIView *btn = [self viewWithTag:997];
        if (btn) {
            btn.hidden = YES;
            btn.alpha = 0.0;
        }
    }
}
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *btn = [self viewWithTag:997];
    if (btn && !btn.hidden && btn.alpha > 0.05 && btn.userInteractionEnabled) {
        CGPoint pInBtn = [self convertPoint:point toView:btn];
        if ([btn pointInside:pInBtn withEvent:event]) {
            return btn;
        }
    }
    return %orig;
}
%new - (void)showBHTikTokDownloadActionSheet {
    AWEAwemeBaseViewController *rootVC = self.viewController;
    if (!rootVC) {
        UIResponder *r = self;
        while (r) {
            if ([r isKindOfClass:%c(AWEAwemeBaseViewController)]) {
                rootVC = (AWEAwemeBaseViewController *)r;
                break;
            }
            r = [r nextResponder];
        }
    }
    if (!rootVC) return;

    UIAlertController *alert = [UIAlertController alertControllerWithTitle:[BHIManager isTurkish] ? @"TweakiTok Menüsü" : @"TweakiTok Menu" message:nil preferredStyle:UIAlertControllerStyleActionSheet];

    if ([BHIManager hideElementButton]) {
        NSString *cleanTitle = self.elementsHidden ? ([BHIManager isTurkish] ? @"Ekranı Göster" : @"Show Elements") : ([BHIManager isTurkish] ? @"Ekranı Temizle" : @"Clean Screen");
        [alert addAction:[UIAlertAction actionWithTitle:cleanTitle style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self toggleBHTikTokHideElements];
        }]];
    }

    if ([rootVC isKindOfClass:%c(AWEFeedCellViewController)]) {
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Download Video" tr:@"Videoyu İndir"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self downloadVideo:rootVC];
        }]];
        if ([BHIManager downloadCoverImage]) {
            [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Download Cover Image" tr:@"Kapak Resmini İndir"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
                [self downloadCoverImage:rootVC];
            }]];
        }

        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Download Music" tr:@"Müziği İndir"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self downloadMusic:rootVC];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Copy Video link" tr:@"Video Bağlantısını Kopyala"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self copyVideo:rootVC];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Copy Music link" tr:@"Müzik Bağlantısını Kopyala"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self copyMusic:rootVC];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Copy Decription" tr:@"Açıklamayı Kopyala"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self copyDecription:rootVC];
        }]];
    } else if ([rootVC isKindOfClass:%c(TTKPhotoAlbumDetailCellController)] || [rootVC isKindOfClass:%c(TTKPhotoAlbumFeedCellController)]) {
        NSInteger currentPhotoIdx = 0;
        @try {
            AWEPlayPhotoAlbumViewController *pac = [rootVC valueForKey:@"_photoAlbumController"];
            if (pac) {
                NSIndexPath *ip = [pac currentIndexPath];
                if (ip) currentPhotoIdx = ip.row;
            }
        } @catch (__unused NSException *e) {}
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Download Current Photo" tr:@"Mevcut Fotoğrafı İndir"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [(id)self downloadPhotos:(id)rootVC photoIndex:(unsigned long)currentPhotoIdx];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Download All Photos" tr:@"Tüm Fotoğrafları İndir"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [(id)self downloadPhotos:(id)rootVC];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Download Music" tr:@"Müziği İndir"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self downloadMusic:rootVC];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Copy Video link" tr:@"Video Bağlantısını Kopyala"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self copyVideo:rootVC];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Copy Music link" tr:@"Müzik Bağlantısını Kopyala"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self copyMusic:rootVC];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Copy Decription" tr:@"Açıklamayı Kopyala"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self copyDecription:rootVC];
        }]];
    } else {
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Download Video" tr:@"Videoyu İndir"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self downloadVideo:rootVC];
        }]];
        if ([BHIManager downloadCoverImage]) {
            [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Download Cover Image" tr:@"Kapak Resmini İndir"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
                [self downloadCoverImage:rootVC];
            }]];
        }

        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Download Music" tr:@"Müziği İndir"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self downloadMusic:rootVC];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Copy Video link" tr:@"Video Bağlantısını Kopyala"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self copyVideo:rootVC];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Copy Music link" tr:@"Müzik Bağlantısını Kopyala"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self copyMusic:rootVC];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Copy Decription" tr:@"Açıklamayı Kopyala"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [self copyDecription:rootVC];
        }]];
    }

    [alert addAction:[UIAlertAction actionWithTitle:[BHIManager localizedString:@"Cancel" tr:@"İptal"] style:UIAlertActionStyleCancel handler:nil]];

    UIViewController *top = topMostController();
    if (alert.popoverPresentationController) {
        alert.popoverPresentationController.sourceView = top.view;
        alert.popoverPresentationController.sourceRect = CGRectMake(top.view.bounds.size.width / 2.0, top.view.bounds.size.height / 2.0, 1.0, 1.0);
    }
    [top presentViewController:alert animated:YES completion:nil];
}
%new - (void)toggleBHTikTokHideElements {
    AWEAwemeBaseViewController *rootVC = self.viewController;
    if ([rootVC.interactionController isKindOfClass:%c(TTKFeedInteractionLegacyMainContainerElement)]) {
        if (self.elementsHidden) {
            self.elementsHidden = false;
            restoreCurrentVideoFromClearDisplay();
        } else {
            self.elementsHidden = true;
            sIsClearDisplayActive = YES;
            [self applyClearDisplayMode:YES];
        }
    }
}
%new - (void)applyClearDisplayMode:(BOOL)clear {
    if (sIsHandlingClearDisplay) {
        UIView *btn = [self viewWithTag:997];
        if (btn) {
            btn.hidden = clear;
            btn.alpha = clear ? 0.0 : 1.0;
        }
        return;
    }
    sIsHandlingClearDisplay = YES;
    AWEAwemeBaseViewController *rootVC = self.viewController;
    if (!rootVC) {
        UIResponder *r = self;
        while (r) {
            if ([r isKindOfClass:%c(AWEAwemeBaseViewController)]) {
                rootVC = (AWEAwemeBaseViewController *)r;
                break;
            }
            r = [r nextResponder];
        }
    }
    if (rootVC) {
        if ([rootVC respondsToSelector:@selector(interactionController)]) {
            id interaction = [rootVC interactionController];
            if ([interaction respondsToSelector:@selector(hideAllElements:exceptArray:)]) {
                [interaction hideAllElements:clear exceptArray:nil];
            }
            if ([interaction respondsToSelector:@selector(setPureMode:animateDuration:)]) {
                [interaction setPureMode:clear animateDuration:(clear ? 0.0 : 0.25)];
            }
        }
        if ([rootVC respondsToSelector:@selector(setPureMode:animated:)]) {
            [rootVC setPureMode:clear animated:YES];
        } else if ([rootVC respondsToSelector:@selector(setPureMode:animation:)]) {
            [rootVC setPureMode:clear animation:YES];
        }
    }
    UIView *btn = [self viewWithTag:997];
    if (btn) {
        btn.hidden = clear;
        btn.alpha = clear ? 0.0 : 1.0;
    }
    sIsHandlingClearDisplay = NO;
}
%new - (UIView *)bhtFindAvatarView:(UIView *)parent {
    if (!parent) return nil;
    if ([parent isKindOfClass:%c(AWEPlayInteractionUserAvatarView)]) {
        return parent;
    }
    for (UIView *sub in parent.subviews) {
        UIView *found = [self bhtFindAvatarView:sub];
        if (found) return found;
    }
    return nil;
}
%new - (void)setupBHTikTokMenu:(UIButton *)sender {
    if (!sender) return;
    BOOL tr = [BHIManager isTurkish];
    AWEAwemeBaseViewController *rootVC = self.viewController;
    if (!rootVC) {
        UIResponder *r = self;
        while (r) {
            if ([r isKindOfClass:%c(AWEAwemeBaseViewController)]) {
                rootVC = (AWEAwemeBaseViewController *)r;
                break;
            }
            r = [r nextResponder];
        }
    }
    if (!rootVC) return;

    NSMutableArray *menuActions = [NSMutableArray array];

    if ([BHIManager hideElementButton]) {
        NSString *cleanTitle = self.elementsHidden ? (tr ? @"Ekranı Göster" : @"Show Elements") : (tr ? @"Ekranı Temizle" : @"Clean Screen");
        UIImage *cleanIcon = [UIImage systemImageNamed:self.elementsHidden ? @"eye" : @"eye.slash"];
        UIAction *cleanAction = [UIAction actionWithTitle:cleanTitle image:cleanIcon identifier:nil handler:^(__kindof UIAction * _Nonnull action) {
            [self toggleBHTikTokHideElements];
            [self setupBHTikTokMenu:sender];
        }];
        [menuActions addObject:cleanAction];
    }

    if ([rootVC isKindOfClass:%c(TTKPhotoAlbumDetailCellController)] || [rootVC isKindOfClass:%c(TTKPhotoAlbumFeedCellController)]) {
        UIAction *dlCurrentPhotoAction = [UIAction actionWithTitle:tr ? @"Mevcut Fotoğrafı İndir" : @"Download Current Photo" image:[UIImage systemImageNamed:@"photo"] identifier:nil handler:^(__kindof UIAction * _Nonnull action) {
            NSInteger idx = 0;
            @try {
                AWEPlayPhotoAlbumViewController *pac = [rootVC valueForKey:@"_photoAlbumController"];
                if (pac) {
                    NSIndexPath *ip = [pac currentIndexPath];
                    if (ip) idx = ip.row;
                }
            } @catch (__unused NSException *e) {}
            [(id)self downloadPhotos:(id)rootVC photoIndex:(unsigned long)idx];
        }];
        [menuActions addObject:dlCurrentPhotoAction];
        UIAction *allPhotosAction = [UIAction actionWithTitle:tr ? @"Tüm Fotoğrafları İndir" : @"Download All Photos" image:[UIImage systemImageNamed:@"photo.on.rectangle"] identifier:nil handler:^(__kindof UIAction * _Nonnull action) {
            [(id)self downloadPhotos:(id)rootVC];
        }];
        [menuActions addObject:allPhotosAction];
    } else {
        UIAction *dlVideoAction = [UIAction actionWithTitle:tr ? @"Videoyu İndir" : @"Download Video" image:[UIImage systemImageNamed:@"film"] identifier:nil handler:^(__kindof UIAction * _Nonnull action) {
            [self downloadVideo:rootVC];
        }];
        [menuActions addObject:dlVideoAction];
        if ([BHIManager downloadCoverImage]) {
            UIAction *dlCoverAction = [UIAction actionWithTitle:tr ? @"Kapak Resmini İndir" : @"Download Cover Image" image:[UIImage systemImageNamed:@"photo"] identifier:nil handler:^(__kindof UIAction * _Nonnull action) {
                [self downloadCoverImage:rootVC];
            }];
            [menuActions addObject:dlCoverAction];
        }
    }

    UIAction *dlMusicAction = [UIAction actionWithTitle:tr ? @"Müziği İndir" : @"Download Music" image:[UIImage systemImageNamed:@"music.note"] identifier:nil handler:^(__kindof UIAction * _Nonnull action) {
        [self downloadMusic:rootVC];
    }];
    [menuActions addObject:dlMusicAction];

    UIAction *copyVideoAction = [UIAction actionWithTitle:tr ? @"Video Bağlantısını Kopyala" : @"Copy Video link" image:[UIImage systemImageNamed:@"link"] identifier:nil handler:^(__kindof UIAction * _Nonnull action) {
        [self copyVideo:rootVC];
    }];
    UIAction *copyMusicAction = [UIAction actionWithTitle:tr ? @"Müzik Bağlantısını Kopyala" : @"Copy Music link" image:[UIImage systemImageNamed:@"link"] identifier:nil handler:^(__kindof UIAction * _Nonnull action) {
        [self copyMusic:rootVC];
    }];
    UIAction *copyDescAction = [UIAction actionWithTitle:tr ? @"Açıklamayı Kopyala" : @"Copy Description" image:[UIImage systemImageNamed:@"note.text"] identifier:nil handler:^(__kindof UIAction * _Nonnull action) {
        [self copyDecription:rootVC];
    }];

    UIMenu *copyMenu = [UIMenu menuWithTitle:tr ? @"Kopyalama Seçenekleri" : @"Copy Menu" image:[UIImage systemImageNamed:@"doc.on.doc"] identifier:nil options:0 children:@[copyVideoAction, copyMusicAction, copyDescAction]];
    [menuActions addObject:copyMenu];

    UIMenu *mainMenu = [UIMenu menuWithTitle:tr ? @"TweakiTok Menüsü" : @"TweakiTok Menu" children:menuActions];
    [sender setMenu:mainMenu];
    sender.showsMenuAsPrimaryAction = YES;
}
%new - (void)bhtMenuButtonHandler:(UIButton *)sender {
    if (@available(iOS 14.0, *)) {
        [self setupBHTikTokMenu:sender];
    }
    [self showBHTikTokDownloadActionSheet];
}
%new - (void)addBHTikTokMenuButton {
    UIView *oldMirror = [self viewWithTag:996];
    if (oldMirror) [oldMirror removeFromSuperview];

    if (![BHIManager downloadButton]) {
        UIView *old = [self viewWithTag:997];
        if (old) [old removeFromSuperview];
        return;
    }

    UIImageSymbolConfiguration *config = [UIImageSymbolConfiguration configurationWithPointSize:25 weight:UIImageSymbolWeightRegular];
    UIImage *icon = [UIImage systemImageNamed:@"ellipsis.circle" withConfiguration:config];
    if (!icon) icon = [UIImage systemImageNamed:@"ellipsis.circle"];

    BHTMenuButton *menuButton = (BHTMenuButton *)[self viewWithTag:997];
    if (!menuButton) {
        menuButton = [BHTMenuButton buttonWithType:UIButtonTypeCustom];
        menuButton.tag = 997;
        menuButton.tintColor = [UIColor whiteColor];
        menuButton.adjustsImageWhenHighlighted = NO;

        [menuButton setImage:icon forState:UIControlStateNormal];

        menuButton.layer.shadowColor = [UIColor blackColor].CGColor;
        menuButton.layer.shadowOffset = CGSizeMake(0, 1);
        menuButton.layer.shadowOpacity = 0.6f;
        menuButton.layer.shadowRadius = 2.0f;

        [menuButton addTarget:self action:@selector(bhtMenuButtonHandler:) forControlEvents:UIControlEventTouchUpInside];
    } else {
        [menuButton setImage:icon forState:UIControlStateNormal];
    }

    UIView *avatarView = [self bhtFindAvatarView:self];
    CGFloat btnW = 40.0;
    CGFloat btnH = 40.0;

    if (avatarView && (avatarView.window || avatarView.bounds.size.width > 0)) {
        CGRect avatarRect = [avatarView convertRect:avatarView.bounds toView:self];
        CGFloat btnX = CGRectGetMidX(avatarRect) - (btnW / 2.0);
        CGFloat btnY = avatarRect.origin.y - btnH + 6.0;
        menuButton.frame = CGRectMake(btnX, btnY, btnW, btnH);
    } else {
        CGFloat screenW = self.bounds.size.width > 0 ? self.bounds.size.width : [UIScreen mainScreen].bounds.size.width;
        CGFloat screenH = self.bounds.size.height > 0 ? self.bounds.size.height : [UIScreen mainScreen].bounds.size.height;
        CGFloat btnX = screenW - btnW - 14.0;
        CGFloat btnY = (screenH * 0.44) - btnH + 16.0;
        menuButton.frame = CGRectMake(btnX, btnY, btnW, btnH);
    }

    if (menuButton.superview != self) {
        [menuButton removeFromSuperview];
        [self addSubview:menuButton];
    }
    [self bringSubviewToFront:menuButton];

    [self setupBHTikTokMenu:menuButton];
    menuButton.hidden = self.elementsHidden;
    menuButton.alpha = self.elementsHidden ? 0.0 : 1.0;
}
%new - (void)downloadHDVideo:(AWEAwemeBaseViewController *)rootVC {
    NSString *as = rootVC.model.itemID;
    NSURL *downloadableURL = [NSURL URLWithString:[NSString stringWithFormat:@"https://tikwm.com/video/media/hdplay/%@.mp4", as]];
    self.fileextension = [rootVC.model.video.playURL bestURLtoDownloadFormat];
    if (downloadableURL) {
        BHDownload *dwManager = [[BHDownload alloc] init];
        [dwManager downloadFileWithURL:downloadableURL];
        [dwManager setDelegate:self];
        self.hud = [JGProgressHUD progressHUDWithStyle:JGProgressHUDStyleDark];
        self.hud.textLabel.text = [BHIManager localizedString:@"Downloading" tr:@"İndiriliyor"];
        [self.hud showInView:topMostController().view];
    }
}
%new - (void)downloadCoverImage:(AWEAwemeBaseViewController *)rootVC {
    AWEAwemeModel *model = rootVC.model;
    AWEURLModel *coverURLModel = model.video.originCover ?: (model.video.coverURL ?: model.video.dynamicCover);
    NSURL *downloadableURL = [coverURLModel bestURLtoDownload];
    if (!downloadableURL && coverURLModel.originURLList.count > 0) {
        downloadableURL = [NSURL URLWithString:coverURLModel.originURLList.firstObject];
    }
    if (!downloadableURL && coverURLModel.urlList.count > 0) {
        downloadableURL = [NSURL URLWithString:coverURLModel.urlList.firstObject];
    }

    if (!downloadableURL) {
        NSString *title = [BHIManager isTurkish] ? @"TweakiTok, Selam" : @"TweakiTok, Hi";
        NSString *desc = [BHIManager isTurkish] ? @"Kapak resmi bağlantısı bulunamadı." : @"Could not obtain cover image download URL.";
        NSString *ok = [BHIManager isTurkish] ? @"Tamam" : @"OK";
        [%c(AWEUIAlertView) showAlertWithTitle:title description:desc image:nil actionButtonTitle:ok cancelButtonTitle:nil actionBlock:nil cancelBlock:nil];
        return;
    }

    self.fileextension = [coverURLModel bestURLtoDownloadFormat] ?: @"jpeg";
    if ([self.fileextension isEqualToString:@"mp4"] || [self.fileextension isEqualToString:@"mp3"]) {
        self.fileextension = @"jpeg";
    }

    BHDownload *dwManager = [[BHDownload alloc] init];
    [dwManager downloadFileWithURL:downloadableURL];
    [dwManager setDelegate:self];
    self.hud = [JGProgressHUD progressHUDWithStyle:JGProgressHUDStyleDark];
    self.hud.textLabel.text = [BHIManager localizedString:@"Downloading" tr:@"İndiriliyor"];
    [self.hud showInView:topMostController().view];
}
%new - (void)downloadVideo:(AWEAwemeBaseViewController *)rootVC {
    NSString *as = rootVC.model.itemID;
    NSURL *downloadableURL = [rootVC.model.video.playURL bestURLtoDownload];
    self.fileextension = [rootVC.model.video.playURL bestURLtoDownloadFormat];
    if (downloadableURL) {
        BHDownload *dwManager = [[BHDownload alloc] init];
        [dwManager downloadFileWithURL:downloadableURL];
        [dwManager setDelegate:self];
        self.hud = [JGProgressHUD progressHUDWithStyle:JGProgressHUDStyleDark];
        self.hud.textLabel.text = [BHIManager localizedString:@"Downloading" tr:@"İndiriliyor"];
        [self.hud showInView:topMostController().view];
    }
}
%new - (void)downloadPhotos:(TTKPhotoAlbumDetailCellController *)rootVC photoIndex:(unsigned long)index {
    NSArray <AWEPhotoAlbumPhoto *> *photos = rootVC.model.photoAlbum.photos;
    if (index >= photos.count) return;
    AWEPhotoAlbumPhoto *currentPhoto = [photos objectAtIndex:index];

    NSURL *downloadableURL = getDownloadURLForPhoto(currentPhoto);
    self.fileextension = getDownloadFormatForPhoto(currentPhoto);
    if (downloadableURL) {
        BHDownload *dwManager = [[BHDownload alloc] init];
        [dwManager downloadFileWithURL:downloadableURL];
        [dwManager setDelegate:self];
        self.hud = [JGProgressHUD progressHUDWithStyle:JGProgressHUDStyleDark];
        self.hud.textLabel.text = [BHIManager localizedString:@"Downloading" tr:@"İndiriliyor"];
        [self.hud showInView:topMostController().view];
    }
}
%new - (void)downloadPhotos:(TTKPhotoAlbumDetailCellController *)rootVC {
    NSArray <AWEPhotoAlbumPhoto *> *photos = rootVC.model.photoAlbum.photos;
    unsigned long photosCount = [photos count];
    NSMutableArray *downloadableURLs = [NSMutableArray array];
    for (int i = 0; i < photosCount; i++) {
        AWEPhotoAlbumPhoto *currentPhoto = [photos objectAtIndex:i];
        NSURL *url = getDownloadURLForPhoto(currentPhoto);
        if (url) {
            [downloadableURLs addObject:url];
        }
    }
    self.fileextension = getDownloadFormatForPhoto(photos.firstObject);
    if (downloadableURLs.count > 0) {
        BHMultipleDownload *dwManager = [[BHMultipleDownload alloc] init];
        [dwManager downloadFiles:downloadableURLs];
        [dwManager setDelegate:self];
        self.hud = [JGProgressHUD progressHUDWithStyle:JGProgressHUDStyleDark];
        self.hud.textLabel.text = [BHIManager localizedString:@"Downloading" tr:@"İndiriliyor"];
        [self.hud showInView:topMostController().view];
    }
}
%new - (void)downloadMusic:(AWEAwemeBaseViewController *)rootVC {
    NSURL *downloadableURL = [((AWEMusicModel *)rootVC.model.music).playURL bestURLtoDownload];
    self.fileextension = [((AWEMusicModel *)rootVC.model.music).playURL bestURLtoDownloadFormat];
    if (downloadableURL) {
        BHDownload *dwManager = [[BHDownload alloc] init];
        [dwManager downloadFileWithURL:downloadableURL];
        [dwManager setDelegate:self];
        self.hud = [JGProgressHUD progressHUDWithStyle:JGProgressHUDStyleDark];
        self.hud.textLabel.text = [BHIManager localizedString:@"Downloading" tr:@"İndiriliyor"];
        [self.hud showInView:topMostController().view];
    }
}
%new - (void)copyMusic:(AWEAwemeBaseViewController *)rootVC {
    NSURL *downloadableURL = [((AWEMusicModel *)rootVC.model.music).playURL bestURLtoDownload];
    if (downloadableURL) {
        UIPasteboard *pasteboard = [UIPasteboard generalPasteboard];
        pasteboard.string = [downloadableURL absoluteString];
    } else {
        NSString *title = [BHIManager localizedString:@"TweakiTok, Hi" tr:@"TweakiTok, Selam"];
        NSString *desc = [BHIManager localizedString:@"Could not copy music link." tr:@"Müzik bağlantısı kopyalanamadı."];
        NSString *ok = [BHIManager localizedString:@"OK" tr:@"Tamam"];
        [%c(AWEUIAlertView) showAlertWithTitle:title description:desc image:nil actionButtonTitle:ok cancelButtonTitle:nil actionBlock:nil cancelBlock:nil];
    }
}
%new - (void)copyVideo:(AWEAwemeBaseViewController *)rootVC {
    NSURL *downloadableURL = [rootVC.model.video.playURL bestURLtoDownload];
    if (downloadableURL) {
        UIPasteboard *pasteboard = [UIPasteboard generalPasteboard];
        pasteboard.string = [downloadableURL absoluteString];
    } else {
        NSString *title = [BHIManager localizedString:@"TweakiTok, Hi" tr:@"TweakiTok, Selam"];
        NSString *desc = [BHIManager localizedString:@"Could not copy video link." tr:@"Video bağlantısı kopyalanamadı."];
        NSString *ok = [BHIManager localizedString:@"OK" tr:@"Tamam"];
        [%c(AWEUIAlertView) showAlertWithTitle:title description:desc image:nil actionButtonTitle:ok cancelButtonTitle:nil actionBlock:nil cancelBlock:nil];
    }
}
%new - (void)copyDecription:(AWEAwemeBaseViewController *)rootVC {
    NSString *video_description = nil;
    @try {
        video_description = [rootVC.model valueForKey:@"desc"];
    } @catch (__unused NSException *exception) {}
    if (video_description.length == 0) {
        video_description = rootVC.model.music_songName;
    }
    if (video_description.length > 0) {
        UIPasteboard *pasteboard = [UIPasteboard generalPasteboard];
        pasteboard.string = video_description;
    } else {
        NSString *title = [BHIManager localizedString:@"TweakiTok, Hi" tr:@"TweakiTok, Selam"];
        NSString *desc = [BHIManager localizedString:@"Could not copy description." tr:@"Açıklama kopyalanamadı."];
        NSString *ok = [BHIManager localizedString:@"OK" tr:@"Tamam"];
        [%c(AWEUIAlertView) showAlertWithTitle:title description:desc image:nil actionButtonTitle:ok cancelButtonTitle:nil actionBlock:nil cancelBlock:nil];
    }
}
%new - (void)downloaderProgress:(float)progress {
    self.hud.detailTextLabel.text = [BHIManager getDownloadingPersent:progress];
}
%new - (void)downloaderDidFinishDownloadingAllFiles:(NSMutableArray<NSURL *> *)downloadedFilePaths {
    [self.hud dismiss];
    if ([BHIManager shareSheet]) {
        [BHIManager showSaveVC:downloadedFilePaths];
    }
    else {
        for (NSURL *url in downloadedFilePaths) {
            NSData *d = [NSData dataWithContentsOfURL:url];
            UIImage *img = d ? [UIImage imageWithData:d] : nil;
            if (img) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil);
                });
            }
        }
        [PHPhotoLibrary requestAuthorization:^(PHAuthorizationStatus status) {
            if (status == PHAuthorizationStatusAuthorized || status == PHAuthorizationStatusLimited) {
                [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
                    for (NSURL *url in downloadedFilePaths) {
                        NSData *data = [NSData dataWithContentsOfURL:url];
                        UIImage *img = data ? [UIImage imageWithData:data] : nil;
                        NSData *jpegData = img ? UIImageJPEGRepresentation(img, 1.0) : data;
                        if (jpegData && jpegData.length > 0) {
                            PHAssetCreationRequest *req = [PHAssetCreationRequest creationRequestForAsset];
                            [req addResourceWithType:PHAssetResourceTypePhoto data:jpegData options:nil];
                        } else {
                            PHAssetResourceCreationOptions *options = [[PHAssetResourceCreationOptions alloc] init];
                            [[PHAssetCreationRequest creationRequestForAsset] addResourceWithType:PHAssetResourceTypePhoto fileURL:url options:options];
                        }
                    }
                } completionHandler:^(BOOL success, NSError * _Nullable error) {
                    dispatch_async(dispatch_get_main_queue(), ^{
                        Class toastCls = NSClassFromString(@"AWEToast");
                        if ([toastCls respondsToSelector:@selector(showSuccess:)]) {
                            [toastCls showSuccess:[BHIManager isTurkish] ? @"Tüm Fotoğraflar Kaydedildi" : @"All Photos Saved"];
                        }
                    });
                }];
            } else {
                dispatch_async(dispatch_get_main_queue(), ^{
                    Class toastCls = NSClassFromString(@"AWEToast");
                    if ([toastCls respondsToSelector:@selector(showSuccess:)]) {
                        [toastCls showSuccess:[BHIManager isTurkish] ? @"Tüm Fotoğraflar Kaydedildi" : @"All Photos Saved"];
                    }
                });
            }
        }];
    }
}
%new - (void)downloaderDidFailureWithError:(NSError *)error {
    if (error) {
        [self.hud dismiss];
    }
}
%new - (void)downloadProgress:(float)progress {
    self.hud.detailTextLabel.text = [BHIManager getDownloadingPersent:progress];
    self.hud.tapOutsideBlock = ^(JGProgressHUD * _Nonnull HUD) {
        self.hud.textLabel.text = [BHIManager localizedString:@"Backgrounding ✌️" tr:@"Arka plana alındı ✌️"];
        [self.hud dismissAfterDelay:0.4];
    };
}
%new - (void)downloadDidFinish:(NSURL *)filePath Filename:(NSString *)fileName {
    [self.hud dismiss];
    NSArray *audioExtensions = @[@"mp3", @"aac", @"wav", @"m4a", @"ogg", @"flac", @"aiff", @"wma"];
    if ([BHIManager shareSheet] || [audioExtensions containsObject:self.fileextension]) {
        [BHIManager showSaveVC:@[filePath]];
    }
    else {
        [BHIManager saveMedia:filePath fileExtension:self.fileextension ?: @"jpeg"];
    }
}
%new - (void)downloadDidFailureWithError:(NSError *)error {
    if (error) {
        [self.hud dismiss];
    }
}
%end

@interface BHTStoryDownloader : NSObject <BHDownloadDelegate, BHMultipleDownloadDelegate>
@property (nonatomic, strong) JGProgressHUD *hud;
@property (nonatomic, strong) NSString *fileextension;
+ (instancetype)shared;
- (void)downloadStoryModel:(AWEAwemeModel *)rawModel;
@end

@implementation BHTStoryDownloader
+ (instancetype)shared {
    static BHTStoryDownloader *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[BHTStoryDownloader alloc] init];
    });
    return instance;
}

- (void)downloadStoryModel:(AWEAwemeModel *)rawModel {
    if (!rawModel && sCurrentActiveStoryCell) {
        rawModel = [sCurrentActiveStoryCell bht_storyModel];
    }
    if (!rawModel) {
        NSString *title = [BHIManager isTurkish] ? @"TweakiTok, Selam" : @"TweakiTok, Hi";
        NSString *desc = [BHIManager isTurkish] ? @"Hikaye medyası bulunamadı." : @"Could not find story media.";
        NSString *ok = [BHIManager isTurkish] ? @"Tamam" : @"OK";
        [%c(AWEUIAlertView) showAlertWithTitle:title description:desc image:nil actionButtonTitle:ok cancelButtonTitle:nil actionBlock:nil cancelBlock:nil];
        return;
    }

    AWEAwemeModel *model = rawModel.currentPlayingStory ?: rawModel;

    // Check multiple photos first
    if (model.photoAlbum.photos.count > 1) {
        NSMutableArray *urls = [NSMutableArray array];
        for (AWEPhotoAlbumPhoto *p in model.photoAlbum.photos) {
            NSURL *u = getDownloadURLForPhoto(p);
            if (u) [urls addObject:u];
        }
        if (urls.count > 0) {
            self.fileextension = getDownloadFormatForPhoto(model.photoAlbum.photos.firstObject);
            BHMultipleDownload *dwManager = [[BHMultipleDownload alloc] init];
            [dwManager downloadFiles:urls];
            [dwManager setDelegate:self];
            self.hud = [JGProgressHUD progressHUDWithStyle:JGProgressHUDStyleDark];
            self.hud.textLabel.text = [BHIManager localizedString:@"Downloading" tr:@"İndiriliyor"];
            [self.hud showInView:topMostController().view];
            return;
        }
    }

    NSURL *downloadURL = nil;
    NSString *format = nil;

    // 1. Single photo in photo album
    if (model.photoAlbum.photos.count > 0) {
        AWEPhotoAlbumPhoto *firstPhoto = model.photoAlbum.photos.firstObject;
        downloadURL = getDownloadURLForPhoto(firstPhoto);
        format = getDownloadFormatForPhoto(firstPhoto);
    }

    // 2. Video story
    if (!downloadURL && model.video.playURL) {
        downloadURL = [model.video.playURL bestURLtoDownload];
        if (!downloadURL && model.video.playURL.originURLList.count > 0) {
            downloadURL = [NSURL URLWithString:model.video.playURL.originURLList.firstObject];
        }
        format = [model.video.playURL bestURLtoDownloadFormat] ?: @"mp4";
    }

    // 3. Fallback originCover for photo story
    if (!downloadURL && model.video.originCover) {
        downloadURL = [model.video.originCover bestURLtoDownload];
        if (!downloadURL && model.video.originCover.originURLList.count > 0) {
            downloadURL = [NSURL URLWithString:model.video.originCover.originURLList.firstObject];
        }
        format = [model.video.originCover bestURLtoDownloadFormat] ?: @"jpeg";
    }

    if (!downloadURL) {
        NSString *title = [BHIManager isTurkish] ? @"TweakiTok, Selam" : @"TweakiTok, Hi";
        NSString *desc = [BHIManager isTurkish] ? @"Hikaye indirme bağlantısı alınamadı." : @"Could not obtain story download URL.";
        NSString *ok = [BHIManager isTurkish] ? @"Tamam" : @"OK";
        [%c(AWEUIAlertView) showAlertWithTitle:title description:desc image:nil actionButtonTitle:ok cancelButtonTitle:nil actionBlock:nil cancelBlock:nil];
        return;
    }

    self.fileextension = format;
    BHDownload *dwManager = [[BHDownload alloc] init];
    [dwManager downloadFileWithURL:downloadURL];
    [dwManager setDelegate:self];

    self.hud = [JGProgressHUD progressHUDWithStyle:JGProgressHUDStyleDark];
    self.hud.textLabel.text = [BHIManager localizedString:@"Downloading" tr:@"İndiriliyor"];
    [self.hud showInView:topMostController().view];
}

- (void)downloadProgress:(float)progress {
    self.hud.detailTextLabel.text = [BHIManager getDownloadingPersent:progress];
    __weak typeof(self) weakSelf = self;
    self.hud.tapOutsideBlock = ^(JGProgressHUD * _Nonnull HUD) {
        weakSelf.hud.textLabel.text = [BHIManager localizedString:@"Backgrounding ✌️" tr:@"Arka plana alındı ✌️"];
        [weakSelf.hud dismissAfterDelay:0.4];
    };
}

- (void)downloadDidFinish:(NSURL *)filePath Filename:(NSString *)fileName {
    NSString *docPath = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSFileManager *manager = [NSFileManager defaultManager];
    NSURL *newFilePath = [[NSURL fileURLWithPath:docPath] URLByAppendingPathComponent:[NSString stringWithFormat:@"%@.%@", [NSUUID UUID].UUIDString, self.fileextension]];
    [manager moveItemAtURL:filePath toURL:newFilePath error:nil];
    [self.hud dismiss];

    NSArray *audioExtensions = @[@"mp3", @"aac", @"wav", @"m4a", @"ogg", @"flac", @"aiff", @"wma"];
    if ([BHIManager shareSheet] || [audioExtensions containsObject:self.fileextension]) {
        [BHIManager showSaveVC:@[newFilePath]];
    } else {
        [BHIManager saveMedia:newFilePath fileExtension:self.fileextension];
        [%c(AWEToast) showSuccess:[BHIManager isTurkish] ? @"Hikaye Kaydedildi" : @"Story Saved"];
    }
}

- (void)downloadDidFailureWithError:(NSError *)error {
    if (error) {
        [self.hud dismiss];
        NSString *title = [BHIManager isTurkish] ? @"Hata" : @"Error";
        NSString *desc = [BHIManager isTurkish] ? @"Hikaye indirilemedi." : @"Failed to download story.";
        NSString *ok = [BHIManager isTurkish] ? @"Tamam" : @"OK";
        [%c(AWEUIAlertView) showAlertWithTitle:title description:desc image:nil actionButtonTitle:ok cancelButtonTitle:nil actionBlock:nil cancelBlock:nil];
    }
}

- (void)downloaderProgress:(float)progress {
    self.hud.detailTextLabel.text = [BHIManager getDownloadingPersent:progress];
}

- (void)downloaderDidFinishDownloadingAllFiles:(NSMutableArray<NSURL *> *)downloadedFilePaths {
    NSString *docPath = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSFileManager *manager = [NSFileManager defaultManager];
    for (NSURL *filePath in downloadedFilePaths) {
        NSURL *newFilePath = [[NSURL fileURLWithPath:docPath] URLByAppendingPathComponent:[NSString stringWithFormat:@"%@.%@", [NSUUID UUID].UUIDString, self.fileextension]];
        [manager moveItemAtURL:filePath toURL:newFilePath error:nil];
        [BHIManager saveMedia:newFilePath fileExtension:self.fileextension];
    }
    [self.hud dismiss];
    [%c(AWEToast) showSuccess:[BHIManager isTurkish] ? @"Hikaye Fotoğrafları Kaydedildi" : @"Story Photos Saved"];
}

- (void)downloaderDidFailureWithError:(NSError *)error {
    if (error) {
        [self.hud dismiss];
    }
}
@end

static AWEShareItem *createStoryDownloadItem(id templateItem, AWEAwemeModel *aweme) {
    AWEShareItem *dlItem = nil;
    Class dlChannelClass = %c(AWEDownloadShareChannel);
    if (dlChannelClass) {
        @try {
            AWEDownloadShareChannel *channel = [[dlChannelClass alloc] init];
            NSUInteger st = 1;
            if (templateItem && [templateItem respondsToSelector:NSSelectorFromString(@"style")]) {
                @try {
                    st = [[templateItem valueForKey:@"style"] unsignedIntegerValue];
                } @catch (__unused NSException *e) {}
            }
            dlItem = [channel makeItemWithStyle:st inView:nil];
        } @catch (__unused NSException *e) {}
    }
    if (!dlItem) {
        Class itemClass = %c(AWEShareItem);
        if (itemClass) {
            @try {
                dlItem = [[itemClass alloc] initWithType:@"bht_story_download"];
            } @catch (__unused NSException *e) {}
        }
    }
    if (!dlItem) return nil;

    [dlItem setTitle:[BHIManager isTurkish] ? @"İndir" : @"Download"];
    UIImage *img = [UIImage systemImageNamed:@"arrow.down.to.line.compact"] ?: [UIImage systemImageNamed:@"arrow.down"];
    if (img) {
        [dlItem setImage:img];
    }
    if (templateItem) {
        @try {
            if ([templateItem respondsToSelector:NSSelectorFromString(@"shareCategory")]) {
                [dlItem setShareCategory:[[templateItem valueForKey:@"shareCategory"] unsignedIntegerValue]];
            }
            if ([templateItem respondsToSelector:NSSelectorFromString(@"style")]) {
                [dlItem setStyle:[[templateItem valueForKey:@"style"] unsignedIntegerValue]];
            }
            if ([templateItem respondsToSelector:NSSelectorFromString(@"iconColorName")]) {
                [dlItem setIconColorName:[templateItem valueForKey:@"iconColorName"]];
            }
            if ([templateItem respondsToSelector:NSSelectorFromString(@"titleColorName")]) {
                [dlItem setTitleColorName:[templateItem valueForKey:@"titleColorName"]];
            }
            if ([templateItem respondsToSelector:NSSelectorFromString(@"iconBackgroundColorName")]) {
                [dlItem setIconBackgroundColorName:[templateItem valueForKey:@"iconBackgroundColorName"]];
            }
        } @catch (__unused NSException *e) {}
    }
    [dlItem setEnabled:YES];

    __weak AWEAwemeModel *weakAweme = aweme;
    [dlItem registerHandler:^(id item) {
        UIViewController *top = topMostController();
        [top dismissViewControllerAnimated:YES completion:^{
            AWEAwemeModel *m = weakAweme ?: sCurrentShareAweme;
            [[BHTStoryDownloader shared] downloadStoryModel:m];
        }];
    } forEvents:1];

    return dlItem;
}



@implementation BHTStoryProgressBar
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.userInteractionEnabled = YES;

        _trackBgView = [[UIView alloc] init];
        _trackBgView.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.35];
        _trackBgView.layer.cornerRadius = 2.0;
        _trackBgView.layer.masksToBounds = YES;
        _trackBgView.userInteractionEnabled = NO;
        [self addSubview:_trackBgView];

        _trackFillView = [[UIView alloc] init];
        _trackFillView.backgroundColor = [UIColor whiteColor];
        _trackFillView.layer.cornerRadius = 2.0;
        _trackFillView.layer.masksToBounds = YES;
        _trackFillView.userInteractionEnabled = NO;
        [self addSubview:_trackFillView];

        _thumbView = [[UIView alloc] init];
        _thumbView.backgroundColor = [UIColor whiteColor];
        _thumbView.layer.cornerRadius = 6.0;
        _thumbView.layer.shadowColor = [UIColor blackColor].CGColor;
        _thumbView.layer.shadowOpacity = 0.5;
        _thumbView.layer.shadowRadius = 2.0;
        _thumbView.layer.shadowOffset = CGSizeMake(0, 1);
        _thumbView.userInteractionEnabled = NO;
        [self addSubview:_thumbView];

        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
        [self addGestureRecognizer:pan];

        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTap:)];
        [self addGestureRecognizer:tap];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    CGFloat trackH = 4.0;
    CGFloat trackY = (h - trackH) / 2.0;

    _trackBgView.frame = CGRectMake(0, trackY, w, trackH);
    CGFloat fillW = w * _progress;
    if (fillW < 0) fillW = 0;
    if (fillW > w) fillW = w;
    _trackFillView.frame = CGRectMake(0, trackY, fillW, trackH);

    CGFloat thumbD = _isDragging ? 16.0 : 12.0;
    _thumbView.layer.cornerRadius = thumbD / 2.0;
    CGFloat thumbX = fillW - (thumbD / 2.0);
    if (thumbX < 0) thumbX = 0;
    if (thumbX > w - thumbD) thumbX = w - thumbD;
    CGFloat thumbY = (h - thumbD) / 2.0;
    _thumbView.frame = CGRectMake(thumbX, thumbY, thumbD, thumbD);
}

- (void)updateProgress:(CGFloat)p {
    if (p < 0.0) p = 0.0;
    if (p > 1.0) p = 1.0;
    _progress = p;
    [self setNeedsLayout];
}

- (void)seekToPercent:(CGFloat)percent {
    if (sCurrentActivePlayerController && [sCurrentActivePlayerController respondsToSelector:@selector(totalDuration)]) {
        double total = [sCurrentActivePlayerController totalDuration];
        if (total > 0) {
            double targetTime = total * percent;
            if ([sCurrentActivePlayerController respondsToSelector:@selector(seekToTime:completion:)]) {
                [sCurrentActivePlayerController seekToTime:targetTime completion:nil];
                return;
            } else if ([sCurrentActivePlayerController respondsToSelector:@selector(setPlayerSeekTime:completion:)]) {
                [sCurrentActivePlayerController setPlayerSeekTime:targetTime completion:nil];
                return;
            }
        }
    }
    if (sCurrentActivePlayerController && [sCurrentActivePlayerController respondsToSelector:@selector(seekToPercent:completeBlock:)]) {
        [sCurrentActivePlayerController seekToPercent:percent completeBlock:nil];
        return;
    }
    if (sCurrentActiveVideoEngine && [sCurrentActiveVideoEngine respondsToSelector:@selector(duration)]) {
        double dur = [sCurrentActiveVideoEngine duration];
        if (dur > 0) {
            double targetTime = dur * percent;
            if ([sCurrentActiveVideoEngine respondsToSelector:@selector(setCurrentPlaybackTime:complete:)]) {
                [sCurrentActiveVideoEngine setCurrentPlaybackTime:targetTime complete:nil];
            } else if ([sCurrentActiveVideoEngine respondsToSelector:@selector(setCurrentPlaybackTime:)]) {
                [sCurrentActiveVideoEngine setCurrentPlaybackTime:targetTime];
            }
        }
    }
}

- (void)handleTap:(UITapGestureRecognizer *)sender {
    CGPoint pt = [sender locationInView:self];
    CGFloat w = self.bounds.size.width;
    if (w <= 0) return;
    CGFloat p = pt.x / w;
    [self updateProgress:p];
    [self seekToPercent:p];
}

- (void)handlePan:(UIPanGestureRecognizer *)sender {
    CGPoint pt = [sender locationInView:self];
    CGFloat w = self.bounds.size.width;
    if (w <= 0) return;
    CGFloat p = pt.x / w;
    if (p < 0.0) p = 0.0;
    if (p > 1.0) p = 1.0;

    if (sender.state == UIGestureRecognizerStateBegan) {
        _isDragging = YES;
        [self updateProgress:p];
    } else if (sender.state == UIGestureRecognizerStateChanged) {
        [self updateProgress:p];
        [self seekToPercent:p];
    } else if (sender.state == UIGestureRecognizerStateEnded || sender.state == UIGestureRecognizerStateCancelled) {
        _isDragging = NO;
        [self updateProgress:p];
        [self seekToPercent:p];
    }
}

- (void)startTimer {
    [self stopTimer];
    __weak typeof(self) weakSelf = self;
    self.timer = [NSTimer scheduledTimerWithTimeInterval:0.1 repeats:YES block:^(NSTimer * _Nonnull timer) {
        [weakSelf tick];
    }];
}

- (void)stopTimer {
    if (self.timer) {
        [self.timer invalidate];
        self.timer = nil;
    }
}

- (void)tick {
    if (_isDragging) return;
    if (!self.window || self.hidden || self.alpha <= 0.01) return;

    double curr = 0;
    double total = 0;
    if (sCurrentActivePlayerController && [sCurrentActivePlayerController respondsToSelector:@selector(currentPlaybackTime)]) {
        curr = [sCurrentActivePlayerController currentPlaybackTime];
    } else if (sCurrentActiveVideoEngine && [sCurrentActiveVideoEngine respondsToSelector:@selector(currentPlaybackTime)]) {
        curr = [sCurrentActiveVideoEngine currentPlaybackTime];
    }

    if (sCurrentActivePlayerController && [sCurrentActivePlayerController respondsToSelector:@selector(totalDuration)]) {
        total = [sCurrentActivePlayerController totalDuration];
    } else if (sCurrentActiveVideoEngine && [sCurrentActiveVideoEngine respondsToSelector:@selector(duration)]) {
        total = [sCurrentActiveVideoEngine duration];
    }

    if (total > 0.1) {
        [self updateProgress:(CGFloat)(curr / total)];
    }
}

- (void)dealloc {
    [self stopTimer];
}
@end

static void bht_layoutProgressBarInView(UIView *parentView) {
    if (!parentView) return;

    // Ensure only ONE progress bar ever exists across the window
    UIWindow *win = parentView.window ?: [UIApplication sharedApplication].keyWindow;
    if (win) {
        NSMutableArray *queue = [NSMutableArray arrayWithObject:win];
        while (queue.count > 0) {
            UIView *cur = queue.firstObject;
            [queue removeObjectAtIndex:0];
            if (cur.tag == 99871 && cur.superview != parentView) {
                [(BHTStoryProgressBar *)cur stopTimer];
                [cur removeFromSuperview];
            }
            for (UIView *sub in cur.subviews) {
                [queue addObject:sub];
            }
        }
    }

    BHTStoryProgressBar *bar = (BHTStoryProgressBar *)[parentView viewWithTag:99871];
    if (![BHIManager progressBar]) {
        if (bar) {
            [bar stopTimer];
            [bar removeFromSuperview];
        }
        return;
    }
    if (!bar) {
        bar = [[BHTStoryProgressBar alloc] initWithFrame:CGRectZero];
        bar.tag = 99871;
        [parentView addSubview:bar];
    }
    CGFloat screenW = parentView.bounds.size.width;
    CGFloat screenH = parentView.bounds.size.height;
    if (screenW <= 0 || screenH <= 0) return;

    CGFloat margin = 16.0;
    CGFloat barH = 26.0;
    CGFloat bottomOffset = 90.0;
    if (@available(iOS 11.0, *)) {
        if (parentView.safeAreaInsets.bottom > 0) {
            bottomOffset = parentView.safeAreaInsets.bottom + 58.0;
        }
    }
    CGFloat barY = screenH - bottomOffset - barH;
    bar.frame = CGRectMake(margin, barY, screenW - (margin * 2.0), barH);
    [parentView bringSubviewToFront:bar];
    [bar startTimer];
}

%hook TTKStory2FeedViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    bht_layoutProgressBarInView(self.view);
}
- (void)viewDidLayoutSubviews {
    %orig;
    bht_layoutProgressBarInView(self.view);
}
- (void)viewWillDisappear:(BOOL)animated {
    %orig;
    BHTStoryProgressBar *bar = [self.view viewWithTag:99871];
    if (bar) [bar stopTimer];
}
%new - (void)bht_layoutStoryProgressBar {
    bht_layoutProgressBarInView(self.view);
}
%end

#pragma mark - Sanitize Sharing Links

static BOOL isTrackingQueryParameter(NSString *name) {
    if (!name || name.length == 0) return NO;
    NSString *lower = [name lowercaseString];

    static NSSet *knownTrackingParams = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        knownTrackingParams = [NSSet setWithObjects:
            @"_t", @"_r", @"_d", @"u_code", @"preview_pb", @"sharer_language",
            @"share_item_id", @"share_link_id", @"share_app_id", @"share_app_name",
            @"share_token", @"source", @"timestamp", @"user_id", @"sec_user_id",
            @"sec_uid", @"tt_from", @"checksum", @"is_from_webapp", @"sender_device",
            @"sender_web_id", @"enter_from", @"enter_method", @"gd_label",
            @"iid", @"mid", @"carrier_region", @"tz_offset", @"app_version",
            @"manifest_version_code", @"channel", @"device_type", @"device_platform",
            @"os_version", @"version_code", @"fbclid", @"gclid", @"msclkid",
            nil];
    });

    if ([knownTrackingParams containsObject:lower]) {
        return YES;
    }

    if ([lower hasPrefix:@"utm_"]) return YES;
    if ([lower hasPrefix:@"_"]) return YES;
    if ([lower hasPrefix:@"tt_"]) return YES;
    if ([lower hasPrefix:@"share_"] || [lower hasSuffix:@"_share"]) return YES;
    if ([lower containsString:@"track"] || [lower containsString:@"affiliate"] || [lower containsString:@"referrer"]) return YES;
    if ([lower hasSuffix:@"_id"] && ([lower containsString:@"sender"] || [lower containsString:@"sharer"] || [lower containsString:@"user"])) {
        return YES;
    }

    return NO;
}

static BOOL isTikTokHost(NSString *host) {
    if (!host) return NO;
    NSString *h = [host lowercaseString];
    return [h isEqualToString:@"tiktok.com"] || [h hasSuffix:@".tiktok.com"] ||
           [h isEqualToString:@"douyin.com"] || [h hasSuffix:@".douyin.com"] ||
           [h isEqualToString:@"tiktokv.com"] || [h hasSuffix:@".tiktokv.com"];
}

static NSURL *sanitizeTikTokURL(NSURL *url) {
    if (!url) return nil;
    if (![BHIManager sanitizeLinks]) return url;

    NSString *host = url.host;
    if (!host || !isTikTokHost(host)) {
        return url;
    }

    NSURLComponents *components = [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO];
    if (!components) return url;

    NSArray<NSURLQueryItem *> *queryItems = components.queryItems;
    if (!queryItems || queryItems.count == 0) {
        return url;
    }

    NSMutableArray<NSURLQueryItem *> *cleanItems = [NSMutableArray array];
    BOOL modified = NO;
    for (NSURLQueryItem *item in queryItems) {
        if (isTrackingQueryParameter(item.name)) {
            modified = YES;
        } else {
            [cleanItems addObject:item];
        }
    }

    if (!modified) {
        return url;
    }

    if (cleanItems.count > 0) {
        components.queryItems = cleanItems;
    } else {
        components.queryItems = nil;
        components.query = nil;
    }

    NSURL *cleanURL = components.URL;
    return cleanURL ?: url;
}

static NSString *sanitizeStringIfContainsTikTokLink(NSString *text) {
    if (!text || text.length == 0) return text;
    if (![BHIManager sanitizeLinks]) return text;

    NSString *lowerText = [text lowercaseString];
    if (![lowerText containsString:@"tiktok"] && ![lowerText containsString:@"douyin"]) {
        return text;
    }

    NSString *trimmed = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSURL *directURL = [NSURL URLWithString:trimmed];
    if (directURL && directURL.scheme && directURL.host && isTikTokHost(directURL.host)) {
        NSURL *clean = sanitizeTikTokURL(directURL);
        return clean ? [clean absoluteString] : text;
    }

    NSError *error = nil;
    NSDataDetector *detector = [NSDataDetector dataDetectorWithTypes:NSTextCheckingTypeLink error:&error];
    if (error || !detector) return text;

    NSArray<NSTextCheckingResult *> *matches = [detector matchesInString:text options:0 range:NSMakeRange(0, text.length)];
    if (matches.count == 0) return text;

    NSMutableString *result = [text mutableCopy];
    for (NSInteger i = (NSInteger)matches.count - 1; i >= 0; i--) {
        NSTextCheckingResult *match = matches[i];
        NSRange matchRange = match.range;
        NSURL *foundURL = match.URL;
        if (!foundURL) {
            NSString *urlStr = [text substringWithRange:matchRange];
            foundURL = [NSURL URLWithString:urlStr];
        }
        if (foundURL && isTikTokHost(foundURL.host)) {
            NSURL *cleanURL = sanitizeTikTokURL(foundURL);
            if (cleanURL) {
                [result replaceCharactersInRange:matchRange withString:[cleanURL absoluteString]];
            }
        }
    }
    return [result copy];
}

static NSString *cleanCommentTextIfPrefixedWithUsername(NSString *text) {
    if (!text || text.length == 0) return text;
    if (![BHIManager copyCommentWithoutUsername]) return text;
    
    if ([text hasPrefix:@"http://"] || [text hasPrefix:@"https://"] || [text hasPrefix:@"www."]) {
        return text;
    }
    
    static NSRegularExpression *sCommentPrefixRegex = nil;
    static dispatch_once_t sCommentRegexOnce;
    dispatch_once(&sCommentRegexOnce, ^{
        sCommentPrefixRegex = [NSRegularExpression regularExpressionWithPattern:@"^@?[^\\s:：]+(?:\\s*\\([^)]*\\))?\\s*[:：]\\s*([\\s\\S]*)$" options:0 error:nil];
    });
    
    if (sCommentPrefixRegex) {
        NSTextCheckingResult *match = [sCommentPrefixRegex firstMatchInString:text options:0 range:NSMakeRange(0, text.length)];
        if (match && match.numberOfRanges > 1) {
            NSRange r = [match rangeAtIndex:1];
            if (r.location != NSNotFound) {
                NSString *remainder = [text substringWithRange:r];
                while ([remainder hasPrefix:@" "]) remainder = [remainder substringFromIndex:1];
                if (remainder.length > 0) {
                    return remainder;
                }
            }
        }
    }
    
    NSArray *separators = @[@": ", @"： ", @"：", @":\n", @":"];
    for (NSString *sep in separators) {
        NSRange sepRange = [text rangeOfString:sep];
        if (sepRange.location != NSNotFound) {
            NSString *prefix = [text substringToIndex:sepRange.location];
            
            // Format 1: "@username: comment"
            if ([prefix hasPrefix:@"@"] && prefix.length >= 2 && prefix.length <= 60 && ![prefix containsString:@"\n"]) {
                NSString *remainder = [text substringFromIndex:sepRange.location + sepRange.length];
                while ([remainder hasPrefix:@" "]) remainder = [remainder substringFromIndex:1];
                if (remainder.length > 0) {
                    return remainder;
                }
            }
            
            // Format 2: "username: comment" or "Nickname: comment"
            if (![prefix hasPrefix:@"@"] && prefix.length >= 1 && prefix.length <= 45 && ![prefix containsString:@"\n"]) {
                NSString *lower = [prefix lowercaseString];
                if (![lower isEqualToString:@"http"] && ![lower isEqualToString:@"https"] && ![lower isEqualToString:@"file"] && ![lower isEqualToString:@"mailto"]) {
                    NSString *remainder = [text substringFromIndex:sepRange.location + sepRange.length];
                    while ([remainder hasPrefix:@" "]) remainder = [remainder substringFromIndex:1];
                    if (remainder.length > 0) {
                        return remainder;
                    }
                }
            }
        }
    }
    
    return text;
}

%hook UIPasteboard
- (void)setString:(NSString *)string {
    if ([BHIManager sanitizeLinks]) {
        string = sanitizeStringIfContainsTikTokLink(string);
    }
    if ([BHIManager copyCommentWithoutUsername]) {
        string = cleanCommentTextIfPrefixedWithUsername(string);
    }
    %orig(string);
}
- (void)setStrings:(NSArray *)strings {
    if (strings) {
        NSMutableArray *newStrings = [NSMutableArray arrayWithCapacity:strings.count];
        for (id str in strings) {
            if ([str isKindOfClass:[NSString class]]) {
                NSString *val = (NSString *)str;
                if ([BHIManager sanitizeLinks]) {
                    val = sanitizeStringIfContainsTikTokLink(val);
                }
                if ([BHIManager copyCommentWithoutUsername]) {
                    val = cleanCommentTextIfPrefixedWithUsername(val);
                }
                [newStrings addObject:val];
            } else {
                [newStrings addObject:str];
            }
        }
        strings = newStrings;
    }
    %orig(strings);
}
- (void)setData:(NSData *)data forPasteboardType:(NSString *)pasteboardType {
    if (data && ([pasteboardType isEqualToString:@"public.utf8-plain-text"] || [pasteboardType isEqualToString:@"public.plain-text"] || [pasteboardType isEqualToString:@"NSStringPboardType"])) {
        NSString *str = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
        if (str) {
            if ([BHIManager sanitizeLinks]) {
                str = sanitizeStringIfContainsTikTokLink(str);
            }
            if ([BHIManager copyCommentWithoutUsername]) {
                str = cleanCommentTextIfPrefixedWithUsername(str);
            }
            data = [str dataUsingEncoding:NSUTF8StringEncoding];
        }
    }
    %orig(data, pasteboardType);
}
- (void)setURL:(NSURL *)url {
    if ([BHIManager sanitizeLinks] && url) {
        url = sanitizeTikTokURL(url);
    }
    %orig(url);
}
- (void)setValue:(id)value forPasteboardType:(NSString *)pasteboardType {
    if ([BHIManager sanitizeLinks] && value) {
        if ([value isKindOfClass:[NSString class]]) {
            value = sanitizeStringIfContainsTikTokLink((NSString *)value);
        } else if ([value isKindOfClass:[NSURL class]]) {
            value = sanitizeTikTokURL((NSURL *)value);
        }
    }
    if ([BHIManager copyCommentWithoutUsername] && [value isKindOfClass:[NSString class]]) {
        value = cleanCommentTextIfPrefixedWithUsername((NSString *)value);
    }
    %orig(value, pasteboardType);
}
- (void)setItems:(NSArray *)items options:(NSDictionary *)options {
    if ([BHIManager sanitizeLinks] && items) {
        NSMutableArray *newItems = [NSMutableArray arrayWithCapacity:items.count];
        for (id item in items) {
            if ([item isKindOfClass:[NSDictionary class]]) {
                NSMutableDictionary *newItem = [((NSDictionary *)item) mutableCopy];
                for (NSString *key in [newItem allKeys]) {
                    id val = newItem[key];
                    if ([val isKindOfClass:[NSString class]]) {
                        NSString *strVal = (NSString *)val;
                        if ([BHIManager sanitizeLinks]) {
                            strVal = sanitizeStringIfContainsTikTokLink(strVal);
                        }
                        if ([BHIManager copyCommentWithoutUsername]) {
                            strVal = cleanCommentTextIfPrefixedWithUsername(strVal);
                        }
                        newItem[key] = strVal;
                    } else if ([val isKindOfClass:[NSURL class]]) {
                        newItem[key] = sanitizeTikTokURL((NSURL *)val);
                    }
                }
                [newItems addObject:newItem];
            } else {
                [newItems addObject:item];
            }
        }
        items = newItems;
    }
    %orig(items, options);
}
- (void)setObjects:(NSArray *)objects {
    if ([BHIManager sanitizeLinks] && objects) {
        NSMutableArray *newObjs = [NSMutableArray arrayWithCapacity:objects.count];
        for (id obj in objects) {
            if ([obj isKindOfClass:[NSString class]]) {
                NSString *strVal = (NSString *)obj;
                if ([BHIManager sanitizeLinks]) {
                    strVal = sanitizeStringIfContainsTikTokLink(strVal);
                }
                if ([BHIManager copyCommentWithoutUsername]) {
                    strVal = cleanCommentTextIfPrefixedWithUsername(strVal);
                }
                [newObjs addObject:strVal];
            } else if ([obj isKindOfClass:[NSURL class]]) {
                [newObjs addObject:sanitizeTikTokURL((NSURL *)obj)];
            } else {
                [newObjs addObject:obj];
            }
        }
        objects = newObjs;
    }
    %orig(objects);
}
- (NSString *)string {
    NSString *orig = %orig;
    if ([BHIManager copyCommentWithoutUsername]) {
        orig = cleanCommentTextIfPrefixedWithUsername(orig);
    }
    return orig;
}
- (NSArray *)strings {
    NSArray *orig = %orig;
    if ([BHIManager copyCommentWithoutUsername] && orig) {
        NSMutableArray *res = [NSMutableArray arrayWithCapacity:orig.count];
        for (id item in orig) {
            if ([item isKindOfClass:[NSString class]]) {
                [res addObject:cleanCommentTextIfPrefixedWithUsername((NSString *)item)];
            } else {
                [res addObject:item];
            }
        }
        return res;
    }
    return orig;
}
%end

%hook _UIConcretePasteboard
- (void)setString:(NSString *)string {
    if ([BHIManager sanitizeLinks]) {
        string = sanitizeStringIfContainsTikTokLink(string);
    }
    if ([BHIManager copyCommentWithoutUsername]) {
        string = cleanCommentTextIfPrefixedWithUsername(string);
    }
    %orig(string);
}
- (void)setStrings:(NSArray *)strings {
    if (strings) {
        NSMutableArray *newStrings = [NSMutableArray arrayWithCapacity:strings.count];
        for (id str in strings) {
            if ([str isKindOfClass:[NSString class]]) {
                NSString *val = (NSString *)str;
                if ([BHIManager sanitizeLinks]) {
                    val = sanitizeStringIfContainsTikTokLink(val);
                }
                if ([BHIManager copyCommentWithoutUsername]) {
                    val = cleanCommentTextIfPrefixedWithUsername(val);
                }
                [newStrings addObject:val];
            } else {
                [newStrings addObject:str];
            }
        }
        strings = newStrings;
    }
    %orig(strings);
}
- (void)setData:(NSData *)data forPasteboardType:(NSString *)pasteboardType {
    if (data && ([pasteboardType isEqualToString:@"public.utf8-plain-text"] || [pasteboardType isEqualToString:@"public.plain-text"] || [pasteboardType isEqualToString:@"NSStringPboardType"])) {
        NSString *str = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
        if (str) {
            if ([BHIManager sanitizeLinks]) {
                str = sanitizeStringIfContainsTikTokLink(str);
            }
            if ([BHIManager copyCommentWithoutUsername]) {
                str = cleanCommentTextIfPrefixedWithUsername(str);
            }
            data = [str dataUsingEncoding:NSUTF8StringEncoding];
        }
    }
    %orig(data, pasteboardType);
}
- (void)setValue:(id)value forPasteboardType:(NSString *)pasteboardType {
    if ([BHIManager sanitizeLinks] && value) {
        if ([value isKindOfClass:[NSString class]]) {
            value = sanitizeStringIfContainsTikTokLink((NSString *)value);
        } else if ([value isKindOfClass:[NSURL class]]) {
            value = sanitizeTikTokURL((NSURL *)value);
        }
    }
    if ([BHIManager copyCommentWithoutUsername] && [value isKindOfClass:[NSString class]]) {
        value = cleanCommentTextIfPrefixedWithUsername((NSString *)value);
    }
    %orig(value, pasteboardType);
}
- (void)setItems:(NSArray *)items options:(NSDictionary *)options {
    if (items) {
        NSMutableArray *newItems = [NSMutableArray arrayWithCapacity:items.count];
        for (id item in items) {
            if ([item isKindOfClass:[NSDictionary class]]) {
                NSMutableDictionary *newItem = [((NSDictionary *)item) mutableCopy];
                for (NSString *key in [newItem allKeys]) {
                    id val = newItem[key];
                    if ([val isKindOfClass:[NSString class]]) {
                        NSString *strVal = (NSString *)val;
                        if ([BHIManager sanitizeLinks]) {
                            strVal = sanitizeStringIfContainsTikTokLink(strVal);
                        }
                        if ([BHIManager copyCommentWithoutUsername]) {
                            strVal = cleanCommentTextIfPrefixedWithUsername(strVal);
                        }
                        newItem[key] = strVal;
                    } else if ([val isKindOfClass:[NSURL class]]) {
                        if ([BHIManager sanitizeLinks]) {
                            newItem[key] = sanitizeTikTokURL((NSURL *)val);
                        }
                    }
                }
                [newItems addObject:newItem];
            } else {
                [newItems addObject:item];
            }
        }
        items = newItems;
    }
    %orig(items, options);
}
- (void)setObjects:(NSArray *)objects {
    if (objects) {
        NSMutableArray *newObjs = [NSMutableArray arrayWithCapacity:objects.count];
        for (id obj in objects) {
            if ([obj isKindOfClass:[NSString class]]) {
                NSString *strVal = (NSString *)obj;
                if ([BHIManager sanitizeLinks]) {
                    strVal = sanitizeStringIfContainsTikTokLink(strVal);
                }
                if ([BHIManager copyCommentWithoutUsername]) {
                    strVal = cleanCommentTextIfPrefixedWithUsername(strVal);
                }
                [newObjs addObject:strVal];
            } else if ([obj isKindOfClass:[NSURL class]]) {
                if ([BHIManager sanitizeLinks]) {
                    [newObjs addObject:sanitizeTikTokURL((NSURL *)obj)];
                } else {
                    [newObjs addObject:obj];
                }
            } else {
                [newObjs addObject:obj];
            }
        }
        objects = newObjs;
    }
    %orig(objects);
}
- (NSString *)string {
    NSString *orig = %orig;
    if ([BHIManager copyCommentWithoutUsername]) {
        orig = cleanCommentTextIfPrefixedWithUsername(orig);
    }
    return orig;
}
- (NSArray *)strings {
    NSArray *orig = %orig;
    if ([BHIManager copyCommentWithoutUsername] && orig) {
        NSMutableArray *res = [NSMutableArray arrayWithCapacity:orig.count];
        for (id item in orig) {
            if ([item isKindOfClass:[NSString class]]) {
                [res addObject:cleanCommentTextIfPrefixedWithUsername((NSString *)item)];
            } else {
                [res addObject:item];
            }
        }
        return res;
    }
    return orig;
}
%end

%hook TTKFeedInteractionLongPressPanelManager
- (void)longPressToggleStableClearMode {
    if (sIsClearDisplayActive) {
        restoreCurrentVideoFromClearDisplay();
    } else {
        sIsClearDisplayActive = YES;
        if (sCurrentActiveCell) {
            if ([sCurrentActiveCell respondsToSelector:@selector(setElementsHidden:)]) {
                [sCurrentActiveCell setElementsHidden:YES];
            }
            if ([sCurrentActiveCell respondsToSelector:@selector(applyClearDisplayMode:)]) {
                [sCurrentActiveCell applyClearDisplayMode:YES];
            }
        }
    }
    %orig;
}
%end

%hook TTKFeedExitClearModeElement
- (void)exitButtonTapped {
    %orig;
    restoreCurrentVideoFromClearDisplay();
}
%end

%hook TTKFeedDeeperCleanModeComponent
- (void)respondCloseButtonClick:(id)sender {
    %orig(sender);
    restoreCurrentVideoFromClearDisplay();
}
- (void)p_exitDeeperCleanModeOnDisappearIfNeeded {
    if ([BHIManager rememberClearDisplay] && sIsClearDisplayActive) {
        return;
    }
    %orig;
}
%end

%hook TTKFeedInteractionSurveyManager
- (void)exitStableClearMode {
    %orig;
    restoreCurrentVideoFromClearDisplay();
}
%end

%hook AWEAwemeBaseViewController
- (void)setPureMode:(BOOL)pure animated:(BOOL)animated {
    if (!sIsHandlingClearDisplay) {
        if (pure) {
            sIsClearDisplayActive = YES;
            if (sCurrentActiveCell && [sCurrentActiveCell respondsToSelector:@selector(viewWithTag:)]) {
                UIView *btn = [sCurrentActiveCell viewWithTag:997];
                if (btn) {
                    btn.hidden = YES;
                    btn.alpha = 0.0;
                }
            }
        } else {
            sIsClearDisplayActive = NO;
            if (sCurrentActiveCell) {
                if ([sCurrentActiveCell respondsToSelector:@selector(setElementsHidden:)]) {
                    [sCurrentActiveCell setElementsHidden:NO];
                }
                if ([sCurrentActiveCell respondsToSelector:@selector(viewWithTag:)]) {
                    UIView *btn = [sCurrentActiveCell viewWithTag:997];
                    if (btn) {
                        btn.hidden = NO;
                        btn.alpha = 1.0;
                    }
                }
            }
            if ([self respondsToSelector:@selector(interactionController)]) {
                id interaction = [self interactionController];
                if ([interaction respondsToSelector:@selector(hideAllElements:exceptArray:)]) {
                    [interaction hideAllElements:NO exceptArray:nil];
                }
            }
        }
    }
    %orig(pure, animated);
}
- (void)setPureMode:(BOOL)pure animation:(BOOL)animation {
    if (!sIsHandlingClearDisplay) {
        if (pure) {
            sIsClearDisplayActive = YES;
            if (sCurrentActiveCell && [sCurrentActiveCell respondsToSelector:@selector(viewWithTag:)]) {
                UIView *btn = [sCurrentActiveCell viewWithTag:997];
                if (btn) {
                    btn.hidden = YES;
                    btn.alpha = 0.0;
                }
            }
        } else {
            sIsClearDisplayActive = NO;
            if (sCurrentActiveCell) {
                if ([sCurrentActiveCell respondsToSelector:@selector(setElementsHidden:)]) {
                    [sCurrentActiveCell setElementsHidden:NO];
                }
                if ([sCurrentActiveCell respondsToSelector:@selector(viewWithTag:)]) {
                    UIView *btn = [sCurrentActiveCell viewWithTag:997];
                    if (btn) {
                        btn.hidden = NO;
                        btn.alpha = 1.0;
                    }
                }
            }
            if ([self respondsToSelector:@selector(interactionController)]) {
                id interaction = [self interactionController];
                if ([interaction respondsToSelector:@selector(hideAllElements:exceptArray:)]) {
                    [interaction hideAllElements:NO exceptArray:nil];
                }
            }
        }
    }
    %orig(pure, animation);
}
- (void)viewDidAppear:(BOOL)animated {
    %orig(animated);
    if ([BHIManager rememberClearDisplay] && sIsClearDisplayActive) {
        if ([self respondsToSelector:@selector(interactionController)]) {
            id interaction = [self interactionController];
            if ([interaction respondsToSelector:@selector(hideAllElements:exceptArray:)]) {
                [interaction hideAllElements:YES exceptArray:nil];
            }
            if ([interaction respondsToSelector:@selector(setPureMode:animateDuration:)]) {
                [interaction setPureMode:YES animateDuration:0];
            }
        }
        if (!sIsHandlingClearDisplay) {
            sIsHandlingClearDisplay = YES;
            if ([self respondsToSelector:@selector(setPureMode:animated:)]) {
                [self setPureMode:YES animated:NO];
            } else if ([self respondsToSelector:@selector(setPureMode:animation:)]) {
                [self setPureMode:YES animation:NO];
            }
            sIsHandlingClearDisplay = NO;
        }
    }
}
- (void)play {
    if (sCurrentActiveAwemeBaseVC != self) {
        bht_onActiveVideoChanged(self);
    }
    if ([BHIManager resumeVideoPlayback]) {
        bht_applyResumePlaybackToVC(self);
    }
    %orig;
}
- (void)pause {
    if ([BHIManager resumeVideoPlayback]) {
        bht_savePlaybackPositionFromVC(self);
    }
    %orig;
}
- (void)stop {
    if ([BHIManager resumeVideoPlayback]) {
        bht_savePlaybackPositionFromVC(self);
    }
    %orig;
}
- (void)containerWillDisplay {
    if ([BHIManager resumeVideoPlayback]) {
        bht_prepareDefaultSeekTimeForVC(self);
    }
    %orig;
}
- (void)containerDidFullyDisplayWithReason:(NSInteger)arg1 {
    if (sCurrentActiveAwemeBaseVC != self) {
        bht_onActiveVideoChanged(self);
    }
    if ([BHIManager resumeVideoPlayback]) {
        bht_applyResumePlaybackToVC(self);
    }
    %orig(arg1);
}
- (void)containerDidEndDisplaying {
    if ([BHIManager resumeVideoPlayback]) {
        bht_savePlaybackPositionFromVC(self);
    }
    if (sCurrentActiveAwemeBaseVC == self) {
        sDidResumeCurrentItem = NO;
    }
    %orig;
}
- (void)prepareForDisplay {
    if ([BHIManager resumeVideoPlayback]) {
        bht_prepareDefaultSeekTimeForVC(self);
    }
    %orig;
}
- (void)configureWithModel:(id)model {
    %orig(model);
    if ([BHIManager resumeVideoPlayback]) {
        bht_prepareDefaultSeekTimeForVC(self);
    }
}
- (void)playerWillLoopPlaying:(id)arg1 {
    if ([BHIManager autoPlay]) {
        if ([self.parentViewController isKindOfClass:%c(AWENewFeedTableViewController)]) {
            [((AWENewFeedTableViewController *)self.parentViewController) scrollToNextVideo];
            return;
        }
    }
    if ([BHIManager resumeVideoPlayback]) {
        NSString *itemID = bht_getAwemeItemID(self);
        if (itemID.length > 0 && sSavedPlaybackPositions) {
            [sSavedPlaybackPositions removeObjectForKey:itemID];
        }
        if ([self respondsToSelector:@selector(setDefaultSeekToTime:)]) {
            [self setDefaultSeekToTime:0.0];
        }
        sDidResumeCurrentItem = NO;
    }
    %orig(arg1);
}
- (void)viewDidDisappear:(BOOL)animated {
    %orig(animated);
    if ([BHIManager resumeVideoPlayback]) {
        bht_savePlaybackPositionFromVC(self);
    }
}
%end

%hook TTKFeedClearModeComponent
- (void)containerViewDidDisappear {
    if ([BHIManager rememberClearDisplay] && sIsClearDisplayActive) {
        return;
    }
    %orig;
}
- (void)_anotherPlayerAppeared:(id)arg1 {
    if ([BHIManager rememberClearDisplay] && sIsClearDisplayActive) {
        return;
    }
    %orig(arg1);
}
- (void)p_resetUnstableClearModeIfNeeded {
    if ([BHIManager rememberClearDisplay] && sIsClearDisplayActive) {
        return;
    }
    %orig;
}
%end

%hook TTKFeedDetailClearModeComponent
- (void)containerViewDidDisappear {
    if ([BHIManager rememberClearDisplay] && sIsClearDisplayActive) {
        return;
    }
    %orig;
}
- (void)_anotherPlayerAppeared:(id)arg1 {
    if ([BHIManager rememberClearDisplay] && sIsClearDisplayActive) {
        return;
    }
    %orig(arg1);
}
- (void)p_resetUnstableClearModeIfNeeded {
    if ([BHIManager rememberClearDisplay] && sIsClearDisplayActive) {
        return;
    }
    %orig;
}
%end

%hook TTKFeedInteractionClearModeManager
- (void)containerDidEndDisplaying {
    if ([BHIManager rememberClearDisplay] && sIsClearDisplayActive) {
        return;
    }
    %orig;
}
%end

%hook UIActivityViewController
- (instancetype)initWithActivityItems:(NSArray *)activityItems applicationActivities:(NSArray *)applicationActivities {
    if ([BHIManager sanitizeLinks] && activityItems) {
        NSMutableArray *newItems = [NSMutableArray arrayWithCapacity:activityItems.count];
        for (id item in activityItems) {
            if ([item isKindOfClass:[NSString class]]) {
                [newItems addObject:sanitizeStringIfContainsTikTokLink((NSString *)item)];
            } else if ([item isKindOfClass:[NSURL class]]) {
                [newItems addObject:sanitizeTikTokURL((NSURL *)item)];
            } else {
                [newItems addObject:item];
            }
        }
        activityItems = newItems;
    }
    return %orig(activityItems, applicationActivities);
}
%end

%hook AWEShareBaseChannel
- (BOOL)prepareWithContext:(id)context {
    if ([BHIManager sanitizeLinks] && context) {
        @try {
            for (NSString *prop in @[@"shareURL", @"targetURL", @"webURL", @"shareLink", @"content", @"title", @"desc", @"description"]) {
                if ([context respondsToSelector:NSSelectorFromString(prop)]) {
                    id val = [context valueForKey:prop];
                    if ([val isKindOfClass:[NSString class]]) {
                        NSString *cleaned = (NSString *)val;
                        if ([BHIManager sanitizeLinks]) {
                            cleaned = sanitizeStringIfContainsTikTokLink(cleaned);
                        }
                        if ([BHIManager copyCommentWithoutUsername]) {
                            cleaned = cleanCommentTextIfPrefixedWithUsername(cleaned);
                        }
                        if (cleaned && ![cleaned isEqualToString:val]) {
                            [context setValue:cleaned forKey:prop];
                        }
                    } else if ([val isKindOfClass:[NSURL class]]) {
                        NSURL *cleaned = sanitizeTikTokURL((NSURL *)val);
                        if (cleaned && ![cleaned isEqual:val]) {
                            [context setValue:cleaned forKey:prop];
                        }
                    }
                }
            }
        } @catch (__unused NSException *e) {}
    }
    return %orig(context);
}
%end

%hook TTKShareConfiguration
- (id)initWithShareContext:(id)context {
    id res = %orig;
    @try {
        if ([context respondsToSelector:NSSelectorFromString(@"aweme")]) {
            sCurrentShareAweme = [context valueForKey:@"aweme"];
        } else if ([context respondsToSelector:@selector(model)]) {
            sCurrentShareAweme = (id)[context model];
        }
        if ([BHIManager sanitizeLinks] && context) {
            for (NSString *prop in @[@"shareURL", @"targetURL", @"webURL", @"shareLink", @"content", @"title", @"desc", @"description"]) {
                if ([context respondsToSelector:NSSelectorFromString(prop)]) {
                    id val = [context valueForKey:prop];
                    if ([val isKindOfClass:[NSString class]]) {
                        NSString *cleaned = (NSString *)val;
                        if ([BHIManager sanitizeLinks]) {
                            cleaned = sanitizeStringIfContainsTikTokLink(cleaned);
                        }
                        if ([BHIManager copyCommentWithoutUsername]) {
                            cleaned = cleanCommentTextIfPrefixedWithUsername(cleaned);
                        }
                        if (cleaned && ![cleaned isEqualToString:val]) {
                            [context setValue:cleaned forKey:prop];
                        }
                    } else if ([val isKindOfClass:[NSURL class]]) {
                        NSURL *cleaned = sanitizeTikTokURL((NSURL *)val);
                        if (cleaned && ![cleaned isEqual:val]) {
                            [context setValue:cleaned forKey:prop];
                        }
                    }
                }
            }
        }
    } @catch (__unused NSException *e) {}
    return res;
}
%end

%hook AWEAwemeModel
- (BOOL)preventDownload {
    if ([BHIManager downloadStory] && self.isStory) {
        return NO;
    }
    return %orig;
}
- (BOOL)allowDownload {
    if ([BHIManager downloadStory] && self.isStory) {
        return YES;
    }
    return %orig;
}
- (BOOL)allowDownloadPhoto {
    if ([BHIManager downloadStory] && self.isStory) {
        return YES;
    }
    return %orig;
}
- (BOOL)allowDownloadWithoutWatermark {
    if ([BHIManager downloadStory] && self.isStory) {
        return YES;
    }
    return %orig;
}
%end

%hook AWEDownloadShareChannel
- (BOOL)prepareWithContext:(id)context {
    if ([BHIManager downloadStory]) {
        return YES;
    }
    return %orig;
}
- (BOOL)isShareItemEnabled {
    if ([BHIManager downloadStory]) {
        return YES;
    }
    return %orig;
}
- (void)shareWithCompletion:(id)completion {
    if ([BHIManager downloadStory]) {
        AWEAwemeModel *m = sCurrentShareAweme;
        if (!m && [self.context respondsToSelector:NSSelectorFromString(@"aweme")]) {
            m = [self.context valueForKey:@"aweme"];
        }
        if (m && (m.isStory || sCurrentActiveStoryCell)) {
            UIViewController *top = topMostController();
            [top dismissViewControllerAnimated:YES completion:^{
                [[BHTStoryDownloader shared] downloadStoryModel:m];
            }];
            if (completion) {
                ((void (^)(BOOL, NSError *))completion)(YES, nil);
            }
            return;
        }
    }
    %orig;
}
%end

%hook TTKNSharePanelViewModel
- (NSArray *)groupedActionItems {
    NSArray *orig = %orig;
    if (![BHIManager downloadStory]) return orig;
    if (!orig || orig.count == 0) return orig;

    BOOL isStory = NO;
    AWEAwemeModel *storyModel = sCurrentShareAweme;
    if (storyModel && storyModel.isStory) isStory = YES;
    if (!isStory && sCurrentActiveStoryCell) {
        isStory = YES;
        if (!storyModel) storyModel = [sCurrentActiveStoryCell bht_storyModel];
    }
    UIViewController *top = topMostController();
    if (!isStory && ([top isKindOfClass:%c(TTKStory2FeedViewController)] || [top.presentingViewController isKindOfClass:%c(TTKStory2FeedViewController)])) {
        isStory = YES;
    }
    if (!isStory) return orig;

    id firstSec = orig.firstObject;
    if ([firstSec isKindOfClass:[NSArray class]]) {
        NSArray *firstSection = (NSArray *)firstSec;
        if (firstSection.count > 0) {
            for (id it in firstSection) {
                if ([it respondsToSelector:@selector(title)] && ([[it title] isEqualToString:@"İndir"] || [[it title] isEqualToString:@"Download"])) {
                    return orig;
                }
            }
            id templateItem = firstSection.firstObject;
            AWEShareItem *dlItem = createStoryDownloadItem(templateItem, storyModel);
            if (dlItem) {
                NSMutableArray *newFirstSection = [NSMutableArray arrayWithObject:dlItem];
                [newFirstSection addObjectsFromArray:firstSection];
                NSMutableArray *newGroups = [orig mutableCopy];
                newGroups[0] = newFirstSection;
                return newGroups;
            }
        }
    }
    return orig;
}

- (NSArray *)actionRowItems {
    NSArray *orig = %orig;
    if (![BHIManager downloadStory]) return orig;
    if (!orig || orig.count == 0) return orig;

    BOOL isStory = NO;
    AWEAwemeModel *storyModel = sCurrentShareAweme;
    if (storyModel && storyModel.isStory) isStory = YES;
    if (!isStory && sCurrentActiveStoryCell) {
        isStory = YES;
        if (!storyModel) storyModel = [sCurrentActiveStoryCell bht_storyModel];
    }
    UIViewController *top = topMostController();
    if (!isStory && ([top isKindOfClass:%c(TTKStory2FeedViewController)] || [top.presentingViewController isKindOfClass:%c(TTKStory2FeedViewController)])) {
        isStory = YES;
    }
    if (!isStory) return orig;

    for (id it in orig) {
        if ([it respondsToSelector:@selector(title)] && ([[it title] isEqualToString:@"İndir"] || [[it title] isEqualToString:@"Download"])) {
            return orig;
        }
    }

    id templateItem = orig.firstObject;
    AWEShareItem *dlItem = createStoryDownloadItem(templateItem, storyModel);
    if (dlItem) {
        NSMutableArray *newItems = [NSMutableArray arrayWithObject:dlItem];
        [newItems addObjectsFromArray:orig];
        return newItems;
    }
    return orig;
}

- (NSArray *)secondRowItems {
    NSArray *orig = %orig;
    if (![BHIManager downloadStory]) return orig;
    if (!orig || orig.count == 0) return orig;

    BOOL isStory = NO;
    AWEAwemeModel *storyModel = sCurrentShareAweme;
    if (storyModel && storyModel.isStory) isStory = YES;
    if (!isStory && sCurrentActiveStoryCell) {
        isStory = YES;
        if (!storyModel) storyModel = [sCurrentActiveStoryCell bht_storyModel];
    }
    UIViewController *top = topMostController();
    if (!isStory && ([top isKindOfClass:%c(TTKStory2FeedViewController)] || [top.presentingViewController isKindOfClass:%c(TTKStory2FeedViewController)])) {
        isStory = YES;
    }
    if (!isStory) return orig;

    for (id it in orig) {
        if ([it respondsToSelector:@selector(title)] && ([[it title] isEqualToString:@"İndir"] || [[it title] isEqualToString:@"Download"])) {
            return orig;
        }
    }

    id templateItem = orig.firstObject;
    AWEShareItem *dlItem = createStoryDownloadItem(templateItem, storyModel);
    if (dlItem) {
        NSMutableArray *newItems = [NSMutableArray arrayWithObject:dlItem];
        [newItems addObjectsFromArray:orig];
        return newItems;
    }
    return orig;
}
%end

%hook AWEURLModel
%new - (NSString *)bestURLtoDownloadFormat {
    NSString *bestURLFormat = nil;
    NSArray *list = self.originURLList.count > 0 ? self.originURLList : self.urlList;
    for (NSString *url in list) {
        NSString *lower = [url lowercaseString];
        if ([lower containsString:@"video_mp4"] || [lower containsString:@".mp4"]) {
            bestURLFormat = @"mp4";
            break;
        } else if ([lower containsString:@"jpeg"] || [lower containsString:@"jpg"]) {
            bestURLFormat = @"jpeg";
            break;
        } else if ([lower containsString:@"png"]) {
            bestURLFormat = @"png";
            break;
        } else if ([lower containsString:@"heic"] || [lower containsString:@"heif"]) {
            bestURLFormat = @"heic";
            break;
        } else if ([lower containsString:@"webp"]) {
            bestURLFormat = @"webp";
            break;
        } else if ([lower containsString:@".mp3"] || [lower containsString:@"audio_mp3"]) {
            bestURLFormat = @"mp3";
            break;
        } else if ([lower containsString:@".m4a"] || [lower containsString:@"audio_m4a"]) {
            bestURLFormat = @"m4a";
            break;
        }
    }
    if (bestURLFormat == nil) {
        bestURLFormat = @"mp4";
    }

    return bestURLFormat;
}
%new - (NSURL *)bestURLtoDownload {
    NSURL *bestURL = nil;
    NSArray *list = self.originURLList.count > 0 ? self.originURLList : self.urlList;
    for (NSString *url in list) {
        NSString *lower = [url lowercaseString];
        if ([lower containsString:@"video_mp4"] || [lower containsString:@"jpeg"] || [lower containsString:@"jpg"] || [lower containsString:@"png"] || [lower containsString:@"webp"] || [lower containsString:@".mp3"]) {
            bestURL = [NSURL URLWithString:url];
            break;
        }
    }

    if (bestURL == nil && list.count > 0) {
        bestURL = [NSURL URLWithString:[list firstObject]];
    }

    return bestURL;
}
%end

%hook NSFileManager
-(BOOL)fileExistsAtPath:(id)arg1 {
	for (NSString *file in jailbreakPaths) {
		if ([arg1 isEqualToString:file]) {
			return NO;
		}
	}
	return %orig;
}
-(BOOL)fileExistsAtPath:(id)arg1 isDirectory:(BOOL*)arg2 {
	for (NSString *file in jailbreakPaths) {
		if ([arg1 isEqualToString:file]) {
			return NO;
		}
	}
	return %orig;
}
%end
%hook BDADeviceHelper
+(bool)isJailBroken {
	return NO;
}
%end

%hook UIDevice
+(bool)btd_isJailBroken {
	return NO;
}
%end

%hook TTInstallUtil
+(bool)isJailBroken {
	return NO;
}
%end

%hook AppsFlyerUtils
+(bool)isJailbrokenWithSkipAdvancedJailbreakValidation:(bool)arg2 {
	return NO;
}
%end

%hook PIPOIAPStoreManager
-(bool)_pipo_isJailBrokenDeviceWithProductID:(id)arg2 orderID:(id)arg3 {
	return NO;
}
%end

%hook IESLiveDeviceInfo
+(bool)isJailBroken {
	return NO;
}
%end

%hook PIPOStoreKitHelper
-(bool)isJailBroken {
	return NO;
}
%end

%hook BDInstallNetworkUtility
+(bool)isJailBroken {
	return NO;
}
%end

%hook TTAdSplashDeviceHelper
+(bool)isJailBroken {
	return NO;
}
%end

%hook GULAppEnvironmentUtil
+(bool)isFromAppStore {
	return YES;
}
+(bool)isAppStoreReceiptSandbox {
	return NO;
}
+(bool)isAppExtension {
	return YES;
}
%end

%hook FBSDKAppEventsUtility
+(bool)isDebugBuild {
	return NO;
}
%end

%hook AWEAPMManager
+(id)signInfo {
	return @"AppStore";
}
%end

%hook NSBundle
-(id)pathForResource:(id)arg1 ofType:(id)arg2 {
	if ([arg2 isEqualToString:@"mobileprovision"]) {
		return nil;
	}
	return %orig;
}
%end
%hook AWESecurity
- (void)resetCollectMode {
	return;
}
%end
%hook MSManagerOV
- (id)setMode {
	return (id (^)(id)) ^{
	};
}
%end
%hook MSConfigOV
- (id)setMode {
	return (id (^)(id)) ^{
	};
}
%end

// Custom offline videos limit (Settings -> Offline Videos -> Videos Limit; key: offline_videos_limit,
// 0/absent = stock behavior). AWEOfflineVideoConfigUtils is the single config authority for the
// offline-videos feature: shouldDownloadCount feeds the download flow, getFinalCountWithCount:
// clamps a requested count to the stock tier cap, isAtMaxDownloadCount stops refills at the cap.
%hook AWEOfflineVideoConfigUtils
+ (NSInteger)shouldDownloadCount {
    NSNumber *custom = [BHIManager offlineVideosLimit];
    if (custom != nil && [custom integerValue] > 0) {
        return [custom integerValue];
    }
    return %orig;
}
+ (NSInteger)defaultShouldDownloadCount {
    NSNumber *custom = [BHIManager offlineVideosLimit];
    if (custom != nil && [custom integerValue] > 0) {
        return [custom integerValue];
    }
    return %orig;
}
+ (int)getFinalCountWithCount:(int)count {
    // only ever raise the stock clamp, never shrink it or alter sentinel values
    int stock = %orig;
    NSNumber *custom = [BHIManager offlineVideosLimit];
    if (custom != nil && [custom integerValue] > 0 && count > stock) {
        return count;
    }
    return stock;
}
+ (BOOL)isAtMaxDownloadCount {
    NSNumber *custom = [BHIManager offlineVideosLimit];
    if (custom != nil && [custom integerValue] > 0) {
        return NO; // don't stop refilling at the stock cap
    }
    return %orig;
}
%end

// Labs: A/B experiment overrides (Settings -> Labs -> A/B Experiment Explorer; key: ab_overrides).
// These are the Libra/ClientAB read accessors verified in MusicallyCore 46.5.0 ObjC metadata.
// The Labs editor preserves original value types, so returning the boxed override is type-safe.
// NOTE: do NOT hook ABTestMonitor*/exposure paths (tracking) — overrides stay local-only.
%hook AWEABTestManager
- (id)getStableValueWithKey:(id)key {
    if ([BHIManager autoTranslateComments]) {
        if ([key isEqualToString:@"commentAutoTranslationDefaultEnabled"] ||
            [key isEqualToString:@"commentAutoTranslation"] ||
            [key isEqualToString:@"commentAutoTranslationNoTipEnabled"] ||
            [key isEqualToString:@"enableCommentAutoTranslation"]) {
            return @(YES);
        }
        if ([key isEqualToString:@"commentAutoTranslationDoNotTranslateByDefaultEnabled"]) {
            return @(NO);
        }
    }
    id override = [BHIManager abOverrides][key];
    if (override) {
        return override;
    }
    return %orig;
}
- (id)getUidABTestValue:(id)key stable:(BOOL)stable defaultValue:(id)defaultValue {
    if ([BHIManager autoTranslateComments]) {
        if ([key isEqualToString:@"commentAutoTranslationDefaultEnabled"] ||
            [key isEqualToString:@"commentAutoTranslation"] ||
            [key isEqualToString:@"commentAutoTranslationNoTipEnabled"] ||
            [key isEqualToString:@"enableCommentAutoTranslation"]) {
            return @(YES);
        }
        if ([key isEqualToString:@"commentAutoTranslationDoNotTranslateByDefaultEnabled"]) {
            return @(NO);
        }
    }
    id override = [BHIManager abOverrides][key];
    if (override) {
        return override;
    }
    return %orig;
}
%end

%hook TTKClientABTestService
- (id)clientABValueFor:(id)key {
    if ([BHIManager autoTranslateComments]) {
        if ([key isEqualToString:@"commentAutoTranslationDefaultEnabled"] ||
            [key isEqualToString:@"commentAutoTranslation"] ||
            [key isEqualToString:@"commentAutoTranslationNoTipEnabled"] ||
            [key isEqualToString:@"enableCommentAutoTranslation"]) {
            return @(YES);
        }
        if ([key isEqualToString:@"commentAutoTranslationDoNotTranslateByDefaultEnabled"]) {
            return @(NO);
        }
    }
    id override = [BHIManager abOverrides][key];
    if (override) {
        return override;
    }
    return %orig;
}
%end

%hook CADisplayLink
- (void)setPreferredFrameRateRange:(CAFrameRateRange)range {
    if ([BHIManager keepRefreshRate]) {
        NSInteger maxFps = [UIScreen mainScreen].maximumFramesPerSecond;
        if (maxFps > 60) {
            range = CAFrameRateRangeMake((float)maxFps, (float)maxFps, (float)maxFps);
        }
    }
    %orig(range);
}
- (void)setPreferredFramesPerSecond:(NSInteger)fps {
    if ([BHIManager keepRefreshRate]) {
        NSInteger maxFps = [UIScreen mainScreen].maximumFramesPerSecond;
        if (maxFps > 60) {
            fps = maxFps;
        }
    }
    %orig(fps);
}
%end

%hook CAAnimation
- (void)setPreferredFrameRateRange:(CAFrameRateRange)range {
    if ([BHIManager keepRefreshRate]) {
        NSInteger maxFps = [UIScreen mainScreen].maximumFramesPerSecond;
        if (maxFps > 60) {
            range = CAFrameRateRangeMake((float)maxFps, (float)maxFps, (float)maxFps);
        }
    }
    %orig(range);
}
%end

// Auto-Translate Comments (Translate comments on load into user's preferred language)
%hook TTKCommentTranslationConfig
- (BOOL)isCommentAutoTranslationEnabled {
    if ([BHIManager autoTranslateComments]) {
        return YES;
    }
    return %orig;
}
- (id)initWithIsCommentAutoTranslationEnabled:(BOOL)arg1 targetLanguageCode:(id)arg2 doNotTranslateLanguageCodes:(id)arg3 {
    if ([BHIManager autoTranslateComments]) {
        arg1 = YES;
    }
    return %orig(arg1, arg2, arg3);
}
%end

%hook AWECommentsTranslationController
- (BOOL)isCommentEligibleForAutomaticTranslation:(id)comment {
    if ([BHIManager autoTranslateComments]) {
        return YES;
    }
    return %orig;
}
- (BOOL)_shouldTranslateCommentUsingSessionSnapshot:(id)comment {
    if ([BHIManager autoTranslateComments]) {
        return YES;
    }
    return %orig;
}
- (BOOL)_isEligibleForInlineTranslation:(id)comment {
    if ([BHIManager autoTranslateComments]) {
        return YES;
    }
    return %orig;
}
%end

%hook AWECommentCellLayoutInfo
- (BOOL)isTranslateDNTMatched {
    if ([BHIManager autoTranslateComments]) {
        return NO;
    }
    return %orig;
}
%end

static void autoTranslateCommentCell(id cell, id comment) {
    if (!cell || ![BHIManager autoTranslateComments]) return;
    
    NSString *cid = nil;
    if (comment) {
        if ([comment respondsToSelector:@selector(commentID)]) {
            #pragma clang diagnostic push
            #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
            cid = [comment performSelector:@selector(commentID)];
            #pragma clang diagnostic pop
        } else if ([comment respondsToSelector:@selector(cid)]) {
            #pragma clang diagnostic push
            #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
            cid = [comment performSelector:@selector(cid)];
            #pragma clang diagnostic pop
        }
    }
    
    if (!cid || cid.length == 0) return;
    
    if (!sAutoTranslatedCommentIDs) {
        sAutoTranslatedCommentIDs = [[NSMutableSet alloc] init];
    }
    
    // Prevent infinite loop: if already processed or translating this comment, exit immediately!
    if ([sAutoTranslatedCommentIDs containsObject:cid]) {
        return;
    }
    [sAutoTranslatedCommentIDs addObject:cid];
    if (sAutoTranslatedCommentIDs.count > 2000) {
        [sAutoTranslatedCommentIDs removeAllObjects];
        [sAutoTranslatedCommentIDs addObject:cid];
    }
    
    dispatch_async(dispatch_get_main_queue(), ^{
        UIButton *btn = nil;
        if ([cell respondsToSelector:@selector(translateButton)]) {
            #pragma clang diagnostic push
            #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
            UIButton *b = [cell performSelector:@selector(translateButton)];
            #pragma clang diagnostic pop
            if (b && !b.hidden && b.alpha > 0.01) {
                btn = b;
            }
        }
        if (!btn && [cell respondsToSelector:@selector(translateNewLineButton)]) {
            #pragma clang diagnostic push
            #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
            UIButton *b = [cell performSelector:@selector(translateNewLineButton)];
            #pragma clang diagnostic pop
            if (b && !b.hidden && b.alpha > 0.01) {
                btn = b;
            }
        }
        if (!btn && [cell isKindOfClass:[UIView class]]) {
            for (UIView *sub in [(UIView *)cell subviews]) {
                if ([sub isKindOfClass:[UIButton class]]) {
                    UIButton *b = (UIButton *)sub;
                    NSString *title = [b titleForState:UIControlStateNormal];
                    if (title && ([title containsString:@"Çevir"] || [title containsString:@"Translat"])) {
                        btn = b;
                        break;
                    }
                }
                for (UIView *sub2 in [sub subviews]) {
                    if ([sub2 isKindOfClass:[UIButton class]]) {
                        UIButton *b = (UIButton *)sub2;
                        NSString *title = [b titleForState:UIControlStateNormal];
                        if (title && ([title containsString:@"Çevir"] || [title containsString:@"Translat"])) {
                            btn = b;
                            break;
                        }
                    }
                }
                if (btn) break;
            }
        }
        
        // If already showing original, DO NOT tap (it is already translated)
        if (btn) {
            NSString *title = [btn titleForState:UIControlStateNormal];
            if (title && (
                [title containsString:@"Orijinal"] ||
                [title containsString:@"Original"])) {
                return;
            }
        }
        
        BOOL isTranslating = NO;
        if ([cell respondsToSelector:@selector(translatingContent)]) {
            isTranslating = ((BOOL (*)(id, SEL))objc_msgSend)(cell, @selector(translatingContent));
        }
        if (!isTranslating && [cell respondsToSelector:@selector(isAnyPartTranslating)]) {
            isTranslating = ((BOOL (*)(id, SEL))objc_msgSend)(cell, @selector(isAnyPartTranslating));
        }
        if (isTranslating) return;
        
        BOOL translatable = (btn && !btn.hidden);
        if (!translatable && [cell respondsToSelector:@selector(commentTextTranslatable)]) {
            translatable = ((BOOL (*)(id, SEL))objc_msgSend)(cell, @selector(commentTextTranslatable));
        }
        if (!translatable && [cell respondsToSelector:@selector(shouldShowCommentTranslationLabel)]) {
            translatable = ((BOOL (*)(id, SEL))objc_msgSend)(cell, @selector(shouldShowCommentTranslationLabel));
        }
        
        if (translatable) {
            if (btn && btn.allTargets.count > 0) {
                [btn sendActionsForControlEvents:UIControlEventTouchUpInside];
            } else if ([cell respondsToSelector:@selector(didTapTranslateButton)]) {
                #pragma clang diagnostic push
                #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
                [cell performSelector:@selector(didTapTranslateButton)];
                #pragma clang diagnostic pop
            }
        }
    });
}

%hook AWECommentPanelBaseCell
- (void)configWithComment:(id)comment {
    %orig;
    autoTranslateCommentCell(self, comment);
}
%end

%hook AWECommentPanelCell
- (void)configWithComment:(id)comment {
    %orig;
    autoTranslateCommentCell(self, comment);
}
%end

static BDImageView *bht_findStickerImageViewInView(UIView *view) {
    if (!view) return nil;
    NSMutableArray *queue = [NSMutableArray arrayWithObject:view];
    while (queue.count > 0) {
        UIView *v = queue.firstObject;
        [queue removeObjectAtIndex:0];
        NSString *className = NSStringFromClass([v class]);
        if ([className containsString:@"CommentMedia"] || 
            [className containsString:@"CommentSticker"] ||
            [className containsString:@"TTKCommentMediaView"] ||
            [className containsString:@"CommentPhoto"]) {
            NSMutableArray *mediaQueue = [NSMutableArray arrayWithObject:v];
            while (mediaQueue.count > 0) {
                UIView *mv = mediaQueue.firstObject;
                [mediaQueue removeObjectAtIndex:0];
                if ([mv isKindOfClass:NSClassFromString(@"BDImageView")]) {
                    return (BDImageView *)mv;
                }
                for (UIView *sub in mv.subviews) {
                    [mediaQueue addObject:sub];
                }
            }
        }
        for (UIView *sub in v.subviews) {
            [queue addObject:sub];
        }
    }
    return nil;
}

static UIView *bht_findCellForComment(id targetComment) {
    if (!targetComment) return nil;
    NSString *targetCID = nil;
    if ([targetComment respondsToSelector:@selector(commentID)]) {
        #pragma clang diagnostic push
        #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        targetCID = [targetComment performSelector:@selector(commentID)];
        #pragma clang diagnostic pop
    } else if ([targetComment respondsToSelector:@selector(cid)]) {
        #pragma clang diagnostic push
        #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        targetCID = [targetComment performSelector:@selector(cid)];
        #pragma clang diagnostic pop
    }

    UIWindow *window = nil;
    if (@available(iOS 13.0, *)) {
        for (UIWindowScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if ([scene isKindOfClass:[UIWindowScene class]] && scene.activationState == UISceneActivationStateForegroundActive) {
                for (UIWindow *w in scene.windows) {
                    if (w.isKeyWindow) {
                        window = w;
                        break;
                    }
                }
            }
        }
    }
    if (!window) {
        window = [UIApplication sharedApplication].keyWindow;
    }
    if (!window) return nil;

    NSMutableArray *queue = [NSMutableArray arrayWithObject:window];
    while (queue.count > 0) {
        UIView *v = queue.firstObject;
        [queue removeObjectAtIndex:0];
        NSString *className = NSStringFromClass([v class]);
        if ([className containsString:@"CommentPanelCell"] || 
            [className containsString:@"CommentPanelBaseCell"] ||
            [className containsString:@"CommentMainCell"] ||
            [className containsString:@"CommentCell"]) {
            id cComment = nil;
            if ([v respondsToSelector:@selector(comment)]) {
                #pragma clang diagnostic push
                #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
                cComment = [v performSelector:@selector(comment)];
                #pragma clang diagnostic pop
            }
            if (cComment) {
                if (cComment == targetComment) return v;
                NSString *cID = nil;
                if ([cComment respondsToSelector:@selector(commentID)]) {
                    #pragma clang diagnostic push
                    #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
                    cID = [cComment performSelector:@selector(commentID)];
                    #pragma clang diagnostic pop
                } else if ([cComment respondsToSelector:@selector(cid)]) {
                    #pragma clang diagnostic push
                    #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
                    cID = [cComment performSelector:@selector(cid)];
                    #pragma clang diagnostic pop
                }
                if (targetCID && cID && [targetCID isEqualToString:cID]) {
                    return v;
                }
            }
        }
        for (UIView *sub in v.subviews) {
            [queue addObject:sub];
        }
    }
    return nil;
}

static void bht_saveCommentStickerFromImageView(BDImageView *imageView) {
    if (!imageView) return;
    id baseImg = [imageView respondsToSelector:@selector(bd_baseImage)] ? [imageView bd_baseImage] : imageView.image;
    if (!baseImg) baseImg = imageView.image;
    if (!baseImg) return;

    BOOL tr = [BHIManager isTurkish];
    NSData *animData = [imageView respondsToSelector:@selector(bd_animatedImageData)] ? [imageView bd_animatedImageData] : nil;
    if (animData && animData.length > 0) {
        [PHPhotoLibrary requestAuthorization:^(PHAuthorizationStatus status) {
            if (status == PHAuthorizationStatusAuthorized || status == PHAuthorizationStatusLimited) {
                [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
                    PHAssetCreationRequest *req = [PHAssetCreationRequest creationRequestForAsset];
                    [req addResourceWithType:PHAssetResourceTypePhoto data:animData options:nil];
                } completionHandler:^(BOOL success, NSError * _Nullable error) {
                    dispatch_async(dispatch_get_main_queue(), ^{
                        Class toastCls = NSClassFromString(@"AWEToast");
                        if (success && [toastCls respondsToSelector:@selector(showSuccess:)]) {
                            [toastCls showSuccess:tr ? @"Çıkartma indirildi" : @"Sticker downloaded"];
                        } else if (!success && [toastCls respondsToSelector:@selector(showError:)]) {
                            [toastCls showError:tr ? @"Çıkartma indirilemedi" : @"Sticker could not be downloaded"];
                        }
                    });
                }];
            } else {
                dispatch_async(dispatch_get_main_queue(), ^{
                    UIImageWriteToSavedPhotosAlbum((UIImage *)baseImg, nil, nil, nil);
                    Class toastCls = NSClassFromString(@"AWEToast");
                    if ([toastCls respondsToSelector:@selector(showSuccess:)]) {
                        [toastCls showSuccess:tr ? @"Çıkartma indirildi" : @"Sticker downloaded"];
                    }
                });
            }
        }];
    } else {
        UIImageWriteToSavedPhotosAlbum((UIImage *)baseImg, nil, nil, nil);
        dispatch_async(dispatch_get_main_queue(), ^{
            Class toastCls = NSClassFromString(@"AWEToast");
            if ([toastCls respondsToSelector:@selector(showSuccess:)]) {
                [toastCls showSuccess:tr ? @"Çıkartma indirildi" : @"Sticker downloaded"];
            }
        });
    }
}

%hook _TtC17TikTokCommentImpl19TTKCommentMediaView
- (void)layoutSubviews {
    %orig;
    BDImageView *iv = bht_findStickerImageViewInView(self);
    if (iv) {
        sLastActiveStickerView = iv;
    }
}
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    %orig;
    BDImageView *iv = bht_findStickerImageViewInView(self);
    if (iv) {
        sLastActiveStickerView = iv;
    }
    bht_scheduleTooltipEnrichment();
}
%end

%hook UIView
%new - (void)bht_downloadStickerAction {
    BDImageView *targetView = sLastActiveStickerView;
    if (!targetView) {
        UIWindow *w = self.window ?: [UIApplication sharedApplication].keyWindow;
        targetView = bht_findStickerImageViewInView(w);
    }
    if (!targetView) {
        UIWindow *w = self.window ?: [UIApplication sharedApplication].keyWindow;
        NSMutableArray *q = [NSMutableArray arrayWithObject:w];
        while (q.count > 0) {
            UIView *v = q.firstObject;
            [q removeObjectAtIndex:0];
            if ([v isKindOfClass:NSClassFromString(@"BDImageView")]) {
                BDImageView *bdiv = (BDImageView *)v;
                if (bdiv.bounds.size.width > 30 && bdiv.bounds.size.height > 30) {
                    targetView = bdiv;
                    break;
                }
            }
            for (UIView *sub in v.subviews) [q addObject:sub];
        }
    }
    if (targetView) {
        bht_saveCommentStickerFromImageView(targetView);
    }
    
    UIResponder *r = self.nextResponder;
    while (r && ![r isKindOfClass:[UIViewController class]]) {
        r = r.nextResponder;
    }
    if ([r isKindOfClass:[UIViewController class]]) {
        [(UIViewController *)r dismissViewControllerAnimated:YES completion:nil];
    } else {
        [self removeFromSuperview];
    }
}
%end

static void bht_injectSaveStickerButtonToBubbleIfNeeded(UIView *menuView, UIView *firstRow);

static void bht_findAndEnrichStickerTooltipBubble(void) {
    if (![BHIManager downloadCommentStickers]) return;
    
    NSMutableArray<UIWindow *> *allWindows = [NSMutableArray array];
    if (@available(iOS 13.0, *)) {
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if ([scene isKindOfClass:[UIWindowScene class]] && scene.activationState == UISceneActivationStateForegroundActive) {
                UIWindowScene *ws = (UIWindowScene *)scene;
                for (UIWindow *w in ws.windows) {
                    if (w && ![allWindows containsObject:w]) {
                        [allWindows addObject:w];
                    }
                }
            }
        }
    }
    UIWindow *kw = [UIApplication sharedApplication].keyWindow;
    if (kw && ![allWindows containsObject:kw]) {
        [allWindows addObject:kw];
    }
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        if (w && ![allWindows containsObject:w]) {
            [allWindows addObject:w];
        }
    }
    
    for (UIWindow *win in allWindows) {
        NSMutableArray *q = [NSMutableArray arrayWithObject:win];
        while (q.count > 0) {
            UIView *v = q.firstObject;
            [q removeObjectAtIndex:0];
            
            if ([v isKindOfClass:[UILabel class]]) {
                UILabel *lbl = (UILabel *)v;
                NSString *t = lbl.text;
                if (t && ([t containsString:@"Çıkartma"] || [t containsString:@"çıkartma"] || [t containsString:@"Sticker"] || [t containsString:@"sticker"])) {
                    BOOL isPanel = NO;
                    UIView *check = lbl;
                    while (check && check != win) {
                        NSString *cName = NSStringFromClass([check class]);
                        if ([cName containsString:@"CommentLongPressPanelActionCell"] || 
                            [cName containsString:@"CommentCellLongPressViewController"] ||
                            [cName containsString:@"TTKCommentCellLongPressViewController"] ||
                            [cName containsString:@"ActionSheet"] ||
                            [cName containsString:@"ActionPanel"]) {
                            isPanel = YES;
                            break;
                        }
                        check = check.superview;
                    }
                    if (!isPanel) {
                        UIView *rowControl = lbl.superview;
                        UIView *menuView = rowControl ? rowControl.superview : nil;
                        if (rowControl && menuView && menuView != win) {
                            bht_injectSaveStickerButtonToBubbleIfNeeded(menuView, rowControl);
                        }
                    }
                }
            }
            for (UIView *sub in v.subviews) {
                [q addObject:sub];
            }
        }
    }
}

static void bht_scheduleTooltipEnrichment(void) {
    if (![BHIManager downloadCommentStickers]) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        bht_findAndEnrichStickerTooltipBubble();
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        bht_findAndEnrichStickerTooltipBubble();
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.30 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        bht_findAndEnrichStickerTooltipBubble();
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.50 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        bht_findAndEnrichStickerTooltipBubble();
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.80 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        bht_findAndEnrichStickerTooltipBubble();
    });
}

static void bht_injectSaveStickerButtonToBubbleIfNeeded(UIView *menuView, UIView *firstRow) {
    if (!menuView || !firstRow || ![BHIManager downloadCommentStickers]) return;
    if ([menuView viewWithTag:88991]) return;
    
    CGFloat rowH = firstRow.bounds.size.height > 20.0 ? firstRow.bounds.size.height : 40.0;
    CGFloat targetW = 236.0;
    CGFloat totalH = rowH * 2.0;
    
    // Saydam arkaplanlar - Gri baloncuğun üstüne koyu katman binmesini engelle
    firstRow.backgroundColor = [UIColor clearColor];
    menuView.backgroundColor = [UIColor clearColor];
    menuView.clipsToBounds = NO;
    
    // 1. Satırı en üste düzgün yerleştir (iç içe girmeyi önle)
    firstRow.frame = CGRectMake(0, 0, targetW, rowH);
    
    // menuView boyutunu iki satırı alacak şekilde ayarla
    CGRect mf = menuView.frame;
    mf.size.width = targetW;
    mf.size.height = totalH;
    menuView.frame = mf;
    
    // Dış gri baloncuğu yukarı doğru genişlet ki ok çıkartmanın üstünde kalsın
    UIView *bubbleContainer = menuView.superview;
    if (bubbleContainer && ![bubbleContainer isKindOfClass:[UIWindow class]]) {
        bubbleContainer.clipsToBounds = NO;
        CGFloat neededBubbleH = totalH + 16.0;
        if (bubbleContainer.bounds.size.height < neededBubbleH) {
            CGFloat diff = neededBubbleH - bubbleContainer.bounds.size.height;
            CGRect bcf = bubbleContainer.frame;
            bcf.origin.y -= diff; // Yukarı doğru genişlet
            bcf.size.height = neededBubbleH;
            if (bcf.size.width < targetW + 16.0) {
                bcf.origin.x -= (targetW + 16.0 - bcf.size.width) / 2.0;
                bcf.size.width = targetW + 16.0;
            }
            bubbleContainer.frame = bcf;
        }
        if (bubbleContainer.layer.mask) {
            bubbleContainer.layer.mask = nil;
            bubbleContainer.layer.cornerRadius = 10.0;
            bubbleContainer.layer.masksToBounds = YES;
            bubbleContainer.backgroundColor = [UIColor colorWithRed:54/255.0 green:54/255.0 blue:56/255.0 alpha:0.98];
        }
    }
    
    // İki satır arasına ince ayırıcı çizgi
    UIView *sep = [menuView viewWithTag:88992];
    if (!sep) {
        sep = [[UIView alloc] initWithFrame:CGRectMake(12, rowH, targetW - 24, 0.5)];
        sep.tag = 88992;
        sep.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.12];
        [menuView addSubview:sep];
    } else {
        sep.frame = CGRectMake(12, rowH, targetW - 24, 0.5);
    }
    
    // 2. Satır: "Çıkartmayı indir" butonu - aynı tasarımda (koyu baloncuk içinde beyaz ikon+metin)
    UIButton *dlBtn = (UIButton *)[menuView viewWithTag:88991];
    if (!dlBtn) {
        dlBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        dlBtn.tag = 88991;
        dlBtn.backgroundColor = [UIColor clearColor];
        
        UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake(14, (rowH - 18) / 2.0, 18, 18)];
        iv.userInteractionEnabled = NO;
        iv.contentMode = UIViewContentModeScaleAspectFit;
        UIImage *icon = nil;
        if (@available(iOS 13.0, *)) {
            UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIImageSymbolWeightRegular];
            icon = [UIImage systemImageNamed:@"arrow.down.to.line" withConfiguration:cfg];
        }
        iv.image = [icon imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
        iv.tintColor = [UIColor colorWithWhite:0.92 alpha:1.0];
        [dlBtn addSubview:iv];
        
        UILabel *tl = [[UILabel alloc] initWithFrame:CGRectMake(40, 0, targetW - 48, rowH)];
        tl.userInteractionEnabled = NO;
        tl.text = [BHIManager isTurkish] ? @"Çıkartmayı indir" : @"Download sticker";
        tl.textColor = [UIColor colorWithWhite:0.92 alpha:1.0];
        tl.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightMedium];
        tl.backgroundColor = [UIColor clearColor];
        [dlBtn addSubview:tl];
        
        [dlBtn addTarget:menuView action:@selector(bht_downloadStickerAction) forControlEvents:UIControlEventTouchUpInside];
        [menuView addSubview:dlBtn];
    }
    dlBtn.frame = CGRectMake(0, rowH + 1.0, targetW, rowH);
}

%hook _TtC17TikTokCommentImpl37TTKCommentSimplifiedLongPressMenuView
- (CGSize)intrinsicContentSize {
    CGSize orig = %orig;
    if ([BHIManager downloadCommentStickers]) {
        CGFloat rowH = orig.height > 0 ? orig.height : 40.0;
        CGFloat w = orig.width > 236.0 ? orig.width : 236.0;
        return CGSizeMake(w, rowH * 2.0 + 4.0);
    }
    return orig;
}

- (CGSize)sizeThatFits:(CGSize)size {
    CGSize orig = %orig(size);
    if ([BHIManager downloadCommentStickers]) {
        CGFloat rowH = orig.height > 0 ? orig.height : 40.0;
        CGFloat w = orig.width > 236.0 ? orig.width : 236.0;
        return CGSizeMake(w, rowH * 2.0 + 4.0);
    }
    return orig;
}

- (void)layoutSubviews {
    %orig;
    for (UIView *sub in self.subviews) {
        if (sub.tag != 88991 && sub.tag != 88992 && sub.frame.size.height > 15.0) {
            bht_injectSaveStickerButtonToBubbleIfNeeded(self, sub);
            break;
        }
    }
}
%end

%hook _TtC17TikTokCommentImplP33_C1E0E7481200C725CEE222241A9497CE10RowControl
- (void)layoutSubviews {
    %orig;
    if ([BHIManager downloadCommentStickers] && self.superview) {
        bht_injectSaveStickerButtonToBubbleIfNeeded(self.superview, self);
    }
}
%end

%hook TTKCommentSimplifiedLongPressViewController
- (void)viewDidLayoutSubviews {
    %orig;
    if ([BHIManager downloadCommentStickers]) {
        self.view.clipsToBounds = NO;
        bht_findAndEnrichStickerTooltipBubble();
    }
}
%end

%hook _TtC17TikTokCommentImpl31CommentLongPressPanelActionCell
- (void)layoutSubviews {
    %orig;
    UIView *oldBtn = [self viewWithTag:88993];
    if (oldBtn) {
        [oldBtn removeFromSuperview];
    }
}
%end

static void bht_setupPanelFullRowStickerDownload(UIViewController *vc) {
    if (!vc || ![BHIManager downloadCommentStickers]) return;
    
    BOOL hasStickerAction = NO;
    UIView *stickerCell = nil;
    UIView *saveCell = nil;
    UIScrollView *containerScroll = nil;
    
    NSMutableArray *q = [NSMutableArray arrayWithObject:vc.view];
    while (q.count > 0) {
        UIView *v = q.firstObject;
        [q removeObjectAtIndex:0];
        
        if ([v isKindOfClass:[UIScrollView class]]) {
            containerScroll = (UIScrollView *)v;
        }
        
        NSString *clsName = NSStringFromClass([v class]);
        if ([clsName containsString:@"CommentLongPressPanelActionCell"]) {
            for (UIView *sub in v.subviews) {
                NSMutableArray *subQ = [NSMutableArray arrayWithObject:sub];
                while (subQ.count > 0) {
                    UIView *sv = subQ.firstObject;
                    [subQ removeObjectAtIndex:0];
                    if ([sv isKindOfClass:[UILabel class]]) {
                        UILabel *lbl = (UILabel *)sv;
                        if (lbl.text) {
                            if ([lbl.text containsString:@"Çıkartma"] || [lbl.text containsString:@"çıkartma"] || [lbl.text containsString:@"Sticker"] || [lbl.text containsString:@"sticker"]) {
                                hasStickerAction = YES;
                                stickerCell = v;
                            } else if ([lbl.text isEqualToString:@"Kaydet"] || [lbl.text isEqualToString:@"Save"]) {
                                saveCell = v;
                            }
                        }
                    }
                    for (UIView *ss in sv.subviews) [subQ addObject:ss];
                }
            }
        }
        for (UIView *sub in v.subviews) {
            [q addObject:sub];
        }
    }
    
    if (!hasStickerAction || !stickerCell) return;
    
    UIView *cardView = stickerCell.superview;
    if (!cardView) return;
    
    // stickerCell henüz yerine oturmamışsa bekle (Row 1 altında olması gerektiği için y >= 35 olmalı)
    if (stickerCell.frame.origin.y < 35.0 || stickerCell.bounds.size.height < 30.0 || cardView.bounds.size.width < 150.0) {
        return;
    }
    
    CGFloat rowH = stickerCell.bounds.size.height > 0 ? stickerCell.bounds.size.height : 50.0;
    CGFloat cellW = stickerCell.bounds.size.width > 0 ? stickerCell.bounds.size.width : cardView.bounds.size.width;
    CGFloat btnY = CGRectGetMaxY(stickerCell.frame);
    
    CGFloat saveCellH = (saveCell && saveCell.superview == cardView) ? saveCell.bounds.size.height : 0;
    CGFloat neededH = btnY + rowH + saveCellH + 4.0;
    
    UIButton *rowBtn = (UIButton *)[cardView viewWithTag:88995];
    if (rowBtn && rowBtn.superview == cardView && !rowBtn.hidden && fabs(cardView.bounds.size.height - neededH) < 2.0 && fabs(rowBtn.frame.origin.y - btnY) < 1.0) {
        return;
    }
    
    // stickerCell içindeki ikon ve metin hizalamasını tam olarak örnek al (pixel-perfect alignment)
    UIImageView *sampleIV = nil;
    UILabel *sampleLbl = nil;
    for (UIView *sub in stickerCell.subviews) {
        if ([sub isKindOfClass:[UIImageView class]]) sampleIV = (UIImageView *)sub;
        else if ([sub isKindOfClass:[UILabel class]]) sampleLbl = (UILabel *)sub;
        for (UIView *sub2 in sub.subviews) {
            if (!sampleIV && [sub2 isKindOfClass:[UIImageView class]]) sampleIV = (UIImageView *)sub2;
            if (!sampleLbl && [sub2 isKindOfClass:[UILabel class]]) sampleLbl = (UILabel *)sub2;
        }
    }
    
    CGFloat iconX = 18.0;
    CGFloat iconW = 22.0;
    CGFloat iconH = 22.0;
    if (sampleIV) {
        CGPoint pt = [sampleIV convertPoint:CGPointZero toView:stickerCell];
        if (pt.x >= 8.0 && pt.x < cellW / 2.0) {
            iconX = pt.x;
        }
        if (sampleIV.bounds.size.width > 10.0) iconW = sampleIV.bounds.size.width;
        if (sampleIV.bounds.size.height > 10.0) iconH = sampleIV.bounds.size.height;
    }
    CGFloat iconY = (rowH - iconH) / 2.0;
    
    CGFloat lblX = 56.0;
    if (sampleLbl) {
        CGPoint pt = [sampleLbl convertPoint:CGPointZero toView:stickerCell];
        if (pt.x >= 25.0 && pt.x < cellW) {
            lblX = pt.x;
        }
    }
    CGFloat lblW = cellW - lblX - 16.0;
    
    // Üst ve alt hücrelerin (Çıkartma kaydedildi ve Kaydet) birebir aynı açık gri rengi (RGB: 44, 44, 44)
    UIColor *cardBg = nil;
    if (stickerCell.backgroundColor && ![stickerCell.backgroundColor isEqual:[UIColor clearColor]] && CGColorGetAlpha(stickerCell.backgroundColor.CGColor) > 0.5) {
        cardBg = stickerCell.backgroundColor;
    } else if (saveCell && saveCell.backgroundColor && ![saveCell.backgroundColor isEqual:[UIColor clearColor]] && CGColorGetAlpha(saveCell.backgroundColor.CGColor) > 0.5) {
        cardBg = saveCell.backgroundColor;
    } else if (cardView.backgroundColor && ![cardView.backgroundColor isEqual:[UIColor clearColor]] && CGColorGetAlpha(cardView.backgroundColor.CGColor) > 0.5) {
        cardBg = cardView.backgroundColor;
    } else {
        cardBg = [UIColor colorWithRed:44.0/255.0 green:44.0/255.0 blue:44.0/255.0 alpha:1.0];
    }
    
    [UIView performWithoutAnimation:^{
        cardView.backgroundColor = cardBg;
        cardView.layer.cornerRadius = 14.0;
        cardView.layer.masksToBounds = YES;
        cardView.clipsToBounds = YES;
        
        CGRect cf = cardView.frame;
        cf.size.height = neededH;
        cardView.frame = cf;
        
        // Üst hücrenin köşe yuvarlaklığını kaldırarak aradaki boşluğu kapat
        if (@available(iOS 11.0, *)) {
            stickerCell.layer.cornerRadius = 0.0;
            stickerCell.layer.maskedCorners = 0;
        }
        stickerCell.backgroundColor = cardBg;
        
        // "Kaydet" hücresi varsa bizim butonun altına kaydır ve en alt köşe yuvarlaklığını ver
        if (saveCell && saveCell != stickerCell && saveCell.superview == cardView) {
            CGRect sf = saveCell.frame;
            sf.origin.y = btnY + rowH;
            sf.size.width = cellW;
            saveCell.frame = sf;
            saveCell.backgroundColor = cardBg;
            if (@available(iOS 11.0, *)) {
                saveCell.layer.cornerRadius = 14.0;
                saveCell.layer.maskedCorners = kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
                saveCell.layer.masksToBounds = YES;
            }
        }
        
        // İnce satır ayırıcı (üst hücre ile bizim buton arasına)
        UIView *rowSep = [cardView viewWithTag:88996];
        if (!rowSep) {
            rowSep = [[UIView alloc] initWithFrame:CGRectMake(lblX, btnY, cellW - lblX, 0.5)];
            rowSep.tag = 88996;
            rowSep.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.08];
            [cardView addSubview:rowSep];
        } else {
            rowSep.frame = CGRectMake(lblX, btnY, cellW - lblX, 0.5);
        }
        rowSep.hidden = NO;
        
        // Alt hücre (Kaydet) varsa onun ile bizim buton arasına da ince satır ayırıcı ekle
        UIView *rowSep2 = [cardView viewWithTag:88999];
        if (saveCell && saveCell.superview == cardView) {
            CGFloat sep2Y = btnY + rowH;
            if (!rowSep2) {
                rowSep2 = [[UIView alloc] initWithFrame:CGRectMake(lblX, sep2Y, cellW - lblX, 0.5)];
                rowSep2.tag = 88999;
                rowSep2.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.08];
                [cardView addSubview:rowSep2];
            } else {
                rowSep2.frame = CGRectMake(lblX, sep2Y, cellW - lblX, 0.5);
            }
            rowSep2.hidden = NO;
        } else if (rowSep2) {
            rowSep2.hidden = YES;
        }
        
        // Buton: üstteki ve alttaki hücrelerle birebir aynı açık gri arkaplan, beyaz ikon
        UIButton *btn = (UIButton *)[cardView viewWithTag:88995];
        if (!btn) {
            btn = [UIButton buttonWithType:UIButtonTypeCustom];
            btn.tag = 88995;
            btn.backgroundColor = cardBg;
            if (saveCell && saveCell.superview == cardView) {
                btn.layer.cornerRadius = 0.0;
                if (@available(iOS 11.0, *)) {
                    btn.layer.maskedCorners = 0;
                }
                btn.layer.masksToBounds = NO;
            } else {
                btn.layer.cornerRadius = 14.0;
                if (@available(iOS 11.0, *)) {
                    btn.layer.maskedCorners = kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
                }
                btn.layer.masksToBounds = YES;
            }
            
            UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake(iconX, iconY, iconW, iconH)];
            iv.tag = 88997;
            iv.userInteractionEnabled = NO;
            iv.contentMode = UIViewContentModeScaleAspectFit;
            
            UIImage *icon = nil;
            if (@available(iOS 13.0, *)) {
                UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:16.5 weight:UIImageSymbolWeightRegular];
                icon = [UIImage systemImageNamed:@"arrow.down.to.line" withConfiguration:cfg];
                if (!icon) icon = [UIImage systemImageNamed:@"square.and.arrow.down" withConfiguration:cfg];
            }
            iv.image = [icon imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
            iv.tintColor = [UIColor whiteColor];
            [btn addSubview:iv];
            
            UILabel *tl = [[UILabel alloc] initWithFrame:CGRectMake(lblX, 0, lblW, rowH)];
            tl.tag = 88998;
            tl.userInteractionEnabled = NO;
            tl.text = [BHIManager isTurkish] ? @"Çıkartmayı indir" : @"Download sticker";
            tl.font = sampleLbl ? sampleLbl.font : [UIFont systemFontOfSize:15.0 weight:UIFontWeightRegular];
            tl.textColor = sampleLbl ? sampleLbl.textColor : [UIColor colorWithWhite:0.92 alpha:1.0];
            tl.backgroundColor = [UIColor clearColor];
            [btn addSubview:tl];
            
            [btn addTarget:vc action:@selector(bht_onPanelFullRowDownloadTapped) forControlEvents:UIControlEventTouchUpInside];
            [cardView addSubview:btn];
        } else {
            btn.backgroundColor = cardBg;
            if (saveCell && saveCell.superview == cardView) {
                btn.layer.cornerRadius = 0.0;
                if (@available(iOS 11.0, *)) {
                    btn.layer.maskedCorners = 0;
                }
                btn.layer.masksToBounds = NO;
            } else {
                btn.layer.cornerRadius = 14.0;
                if (@available(iOS 11.0, *)) {
                    btn.layer.maskedCorners = kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
                }
                btn.layer.masksToBounds = YES;
            }
            
            UIImageView *iv = (UIImageView *)[btn viewWithTag:88997];
            if (iv) {
                iv.frame = CGRectMake(iconX, iconY, iconW, iconH);
                iv.tintColor = [UIColor whiteColor];
            }
            UILabel *tl = (UILabel *)[btn viewWithTag:88998];
            if (tl) {
                tl.frame = CGRectMake(lblX, 0, lblW, rowH);
                tl.text = [BHIManager isTurkish] ? @"Çıkartmayı indir" : @"Download sticker";
                if (sampleLbl) {
                    tl.font = sampleLbl.font;
                    tl.textColor = sampleLbl.textColor;
                }
            }
        }
        
        btn.frame = CGRectMake(0, btnY, cellW, rowH);
        btn.hidden = NO;
        
        if (containerScroll) {
            CGFloat totalScrollH = CGRectGetMaxY(cardView.frame) + 32.0;
            if (containerScroll.contentSize.height < totalScrollH) {
                containerScroll.contentSize = CGSizeMake(containerScroll.contentSize.width, totalScrollH);
            }
        }
    }];
}

%hook _TtC17TikTokCommentImpl34CommentCellLongPressViewController
- (void)viewWillAppear:(BOOL)animated {
    %orig;
    bht_setupPanelFullRowStickerDownload(self);
}
- (void)viewDidLayoutSubviews {
    %orig;
    bht_setupPanelFullRowStickerDownload(self);
}

%new - (void)bht_onPanelFullRowDownloadTapped {
    BDImageView *targetView = sLastActiveStickerView;
    if (!targetView) {
        UIWindow *w = self.view.window ?: [UIApplication sharedApplication].keyWindow;
        targetView = bht_findStickerImageViewInView(w);
    }
    if (!targetView) {
        UIWindow *w = self.view.window ?: [UIApplication sharedApplication].keyWindow;
        NSMutableArray *q = [NSMutableArray arrayWithObject:w];
        while (q.count > 0) {
            UIView *v = q.firstObject;
            [q removeObjectAtIndex:0];
            if ([v isKindOfClass:NSClassFromString(@"BDImageView")]) {
                BDImageView *bdiv = (BDImageView *)v;
                if (bdiv.bounds.size.width > 30 && bdiv.bounds.size.height > 30) {
                    targetView = bdiv;
                    break;
                }
            }
            for (UIView *sub in v.subviews) [q addObject:sub];
        }
    }
    if (targetView) {
        bht_saveCommentStickerFromImageView(targetView);
    }
    [self dismissViewControllerAnimated:YES completion:nil];
}
%end

%hook TTKCommentCellLongPressViewController
- (void)viewWillAppear:(BOOL)animated {
    %orig;
    bht_setupPanelFullRowStickerDownload(self);
}
- (void)viewDidLayoutSubviews {
    %orig;
    bht_setupPanelFullRowStickerDownload(self);
}

%new - (void)bht_onPanelFullRowDownloadTapped {
    BDImageView *targetView = sLastActiveStickerView;
    if (!targetView) {
        UIWindow *w = self.view.window ?: [UIApplication sharedApplication].keyWindow;
        targetView = bht_findStickerImageViewInView(w);
    }
    if (!targetView) {
        UIWindow *w = self.view.window ?: [UIApplication sharedApplication].keyWindow;
        NSMutableArray *q = [NSMutableArray arrayWithObject:w];
        while (q.count > 0) {
            UIView *v = q.firstObject;
            [q removeObjectAtIndex:0];
            if ([v isKindOfClass:NSClassFromString(@"BDImageView")]) {
                BDImageView *bdiv = (BDImageView *)v;
                if (bdiv.bounds.size.width > 30 && bdiv.bounds.size.height > 30) {
                    targetView = bdiv;
                    break;
                }
            }
            for (UIView *sub in v.subviews) [q addObject:sub];
        }
    }
    if (targetView) {
        bht_saveCommentStickerFromImageView(targetView);
    }
    [self dismissViewControllerAnimated:YES completion:nil];
}
%end

%hook TTKCommentListRowActionHandler
- (void)showActionSheetController:(TUXActionSheetController *)controller {
    if ([BHIManager downloadCommentStickers] && controller) {
        BOOL hasSticker = NO;
        for (id act in [controller actions]) {
            if ([act respondsToSelector:@selector(title)]) {
                NSString *actTitle = [act title];
                if ([actTitle containsString:@"Çıkartma"] || 
                    [actTitle containsString:@"çıkartma"] || 
                    [actTitle containsString:@"Sticker"] || 
                    [actTitle containsString:@"sticker"]) {
                    hasSticker = YES;
                    break;
                }
            }
        }

        id comment = nil;
        if ([self respondsToSelector:@selector(selectedComment)]) {
            comment = [self selectedComment];
        }
        if (!comment && [self respondsToSelector:@selector(context)]) {
            id ctx = [self context];
            if ([ctx respondsToSelector:@selector(comment)]) comment = [ctx comment];
            else if ([ctx respondsToSelector:@selector(commentModel)]) comment = [ctx commentModel];
        }

        UIView *cell = nil;
        if ([self respondsToSelector:@selector(context)]) {
            id ctx = [self context];
            if ([ctx respondsToSelector:@selector(cell)]) {
                cell = [ctx cell];
            }
        }
        if (!cell && comment) {
            cell = bht_findCellForComment(comment);
        }

        BDImageView *stickerView = bht_findStickerImageViewInView(cell);
        if (stickerView) {
            hasSticker = YES;
        }

        if (hasSticker) {
            BOOL alreadyHasDownload = NO;
            for (id act in [controller actions]) {
                if ([act respondsToSelector:@selector(title)]) {
                    NSString *t = [act title];
                    if ([t isEqualToString:@"İndir"] || [t isEqualToString:@"Download"]) {
                        alreadyHasDownload = YES;
                        break;
                    }
                }
            }

            if (!alreadyHasDownload) {
                NSString *title = [BHIManager isTurkish] ? @"İndir" : @"Download";
                UIImage *iconImg = nil;
                if (@available(iOS 13.0, *)) {
                    iconImg = [UIImage systemImageNamed:@"arrow.down.to.line"];
                    if (!iconImg) {
                        iconImg = [UIImage systemImageNamed:@"square.and.arrow.down"];
                    }
                }
                if (!iconImg) {
                    iconImg = [UIImage imageNamed:@"icon_download"];
                }

                void (^downloadHandler)(TUXActionSheetAction *) = ^(TUXActionSheetAction *act) {
                    BDImageView *targetView = stickerView;
                    if (!targetView) {
                        UIView *c = cell ?: bht_findCellForComment(comment);
                        targetView = bht_findStickerImageViewInView(c);
                    }
                    if (!targetView) {
                        UIWindow *w = [UIApplication sharedApplication].keyWindow;
                        targetView = bht_findStickerImageViewInView(w);
                    }
                    if (targetView) {
                        bht_saveCommentStickerFromImageView(targetView);
                    }
                };

                TUXActionSheetAction *downloadAction = nil;
                Class actionCls = NSClassFromString(@"TUXActionSheetAction");
                if ([actionCls respondsToSelector:@selector(actionWithStyle:title:subtitle:image:imageLabel:handler:)]) {
                    downloadAction = [actionCls actionWithStyle:0 title:title subtitle:nil image:iconImg imageLabel:nil handler:downloadHandler];
                } else if ([actionCls respondsToSelector:@selector(actionWithStyle:title:subtitle:image:handler:)]) {
                    downloadAction = [actionCls actionWithStyle:0 title:title subtitle:nil image:iconImg handler:downloadHandler];
                } else if ([actionCls respondsToSelector:@selector(actionWithStyle:title:handler:)]) {
                    downloadAction = [actionCls actionWithStyle:0 title:title handler:downloadHandler];
                } else {
                    downloadAction = [[actionCls alloc] initWithStyle:0 title:title subtitle:nil image:iconImg imageLabel:nil handler:downloadHandler];
                }

                if (downloadAction) {
                    [controller addAction:downloadAction];
                }
            }
        }
    }
    %orig;
}
%end

// ============================================================
// SENARYO 2: Sticker Viewer (Resim 3)
// Çıkartmaya tıklandığında açılan Paylaş/Kaydet sheet'i.
// Pembe "Kaydet" butonunun sağına indirme ikonu eklenir.
// ============================================================

static void bht_injectDownloadIconIntoStickerViewer(UIView *view) {
    if (![BHIManager downloadCommentStickers] || !view) return;
    
    // "Kaydet" metnine sahip pembe/kırmızı butonu bul
    UIButton *saveBtn = nil;
    NSMutableArray *q2 = [NSMutableArray arrayWithObject:view];
    while (q2.count > 0) {
        UIView *v = q2.firstObject;
        [q2 removeObjectAtIndex:0];
        if ([v isKindOfClass:[UIButton class]]) {
            UIButton *b = (UIButton *)v;
            NSString *title = [b titleForState:UIControlStateNormal];
            if (!title) {
                for (UIView *sub in b.subviews) {
                    if ([sub isKindOfClass:[UILabel class]]) {
                        title = [(UILabel *)sub text];
                        if (title) break;
                    }
                }
            }
            if (title && ([title isEqualToString:@"Kaydet"] || [title isEqualToString:@"Save"])) {
                saveBtn = b;
                break;
            }
        }
        for (UIView *sub in v.subviews) [q2 addObject:sub];
    }
    
    if (!saveBtn) return;
    if ([saveBtn viewWithTag:88999]) {
        UIButton *existingBtn = (UIButton *)[saveBtn viewWithTag:88999];
        CGFloat btnW = saveBtn.bounds.size.width;
        CGFloat btnH = saveBtn.bounds.size.height > 0 ? saveBtn.bounds.size.height : 44.0;
        if (btnW > 0) {
            existingBtn.frame = CGRectMake(btnW - 48.0, 0, 48.0, btnH);
        }
        return;
    }
    
    CGFloat btnW = saveBtn.bounds.size.width;
    CGFloat btnH = saveBtn.bounds.size.height > 0 ? saveBtn.bounds.size.height : 44.0;
    if (btnW <= 0) return;
    
    // Doğrudan saveBtn içine en sağa hizalı ekliyoruz
    UIButton *dlIconBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    dlIconBtn.tag = 88999;
    dlIconBtn.frame = CGRectMake(btnW - 48.0, 0, 48.0, btnH);
    dlIconBtn.backgroundColor = [UIColor clearColor];
    
    UIImage *dlIcon = nil;
    if (@available(iOS 13.0, *)) {
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:17.0 weight:UIImageSymbolWeightSemibold];
        dlIcon = [UIImage systemImageNamed:@"arrow.down.to.line" withConfiguration:cfg];
        if (!dlIcon) dlIcon = [UIImage systemImageNamed:@"square.and.arrow.down" withConfiguration:cfg];
    }
    
    UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake((48.0 - 20.0) / 2.0, (btnH - 20.0) / 2.0, 20.0, 20.0)];
    iv.userInteractionEnabled = NO;
    iv.contentMode = UIViewContentModeScaleAspectFit;
    iv.image = [dlIcon imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    iv.tintColor = [UIColor whiteColor];
    [dlIconBtn addSubview:iv];
    
    dlIconBtn.userInteractionEnabled = YES;
    [dlIconBtn addTarget:dlIconBtn action:@selector(bht_stickerViewerDownloadTapped) forControlEvents:UIControlEventTouchUpInside];
    
    saveBtn.clipsToBounds = NO;
    saveBtn.userInteractionEnabled = YES;
    [saveBtn addSubview:dlIconBtn];
}

%hook _TtC17TikTokIMImplSwift34IMStickerDetailPanelViewController
- (void)viewDidLayoutSubviews {
    %orig;
    if ([BHIManager downloadCommentStickers]) {
        bht_injectDownloadIconIntoStickerViewer(self.view);
    }
}
%end

%hook _TtC17TikTokIMImplSwift40IMStickerDetailPanelActionViewController
- (void)viewDidLayoutSubviews {
    %orig;
    if ([BHIManager downloadCommentStickers]) {
        bht_injectDownloadIconIntoStickerViewer(self.view);
    }
}
%end

%hook UIView
%new - (void)bht_stickerViewerDownloadTapped {
    BDImageView *targetView = sLastActiveStickerView;
    if (!targetView) {
        UIWindow *w = self.window ?: [UIApplication sharedApplication].keyWindow;
        targetView = bht_findStickerImageViewInView(w);
    }
    if (!targetView) {
        UIWindow *w = self.window ?: [UIApplication sharedApplication].keyWindow;
        NSMutableArray *q = [NSMutableArray arrayWithObject:w];
        while (q.count > 0) {
            UIView *v = q.firstObject;
            [q removeObjectAtIndex:0];
            if ([v isKindOfClass:NSClassFromString(@"BDImageView")]) {
                BDImageView *bdiv = (BDImageView *)v;
                if (bdiv.bounds.size.width > 40 && bdiv.bounds.size.height > 40) {
                    targetView = bdiv;
                    break;
                }
            }
            for (UIView *sub in v.subviews) [q addObject:sub];
        }
    }
    if (targetView) {
        bht_saveCommentStickerFromImageView(targetView);
    }
}
%end

%hook TTKLanguageViewController
- (void)viewWillDisappear:(BOOL)animated {
    %orig;
    [BHIManager handleTikTokLanguageDidChange];
}
- (void)viewDidDisappear:(BOOL)animated {
    %orig;
    [BHIManager handleTikTokLanguageDidChange];
}
%end

%hook AWEChooseLanguageViewController
- (void)viewWillDisappear:(BOOL)animated {
    %orig;
    [BHIManager handleTikTokLanguageDidChange];
}
- (void)viewDidDisappear:(BOOL)animated {
    %orig;
    [BHIManager handleTikTokLanguageDidChange];
}
%end

%ctor {
    jailbreakPaths = @[
        @"/Applications/Cydia.app", @"/Applications/blackra1n.app",
        @"/Applications/FakeCarrier.app", @"/Applications/Icy.app",
        @"/Applications/IntelliScreen.app", @"/Applications/MxTube.app",
        @"/Applications/RockApp.app", @"/Applications/SBSettings.app", @"/Applications/WinterBoard.app",
        @"/.cydia_no_stash", @"/.installed_unc0ver", @"/.bootstrapped_electra",
        @"/usr/libexec/cydia/firmware.sh", @"/usr/libexec/ssh-keysign", @"/usr/libexec/sftp-server",
        @"/usr/bin/ssh", @"/usr/bin/sshd", @"/usr/sbin/sshd",
        @"/var/lib/cydia", @"/var/lib/dpkg/info/mobilesubstrate.md5sums",
        @"/var/log/apt", @"/usr/share/jailbreak/injectme.plist", @"/usr/sbin/frida-server",
        @"/Library/MobileSubstrate/CydiaSubstrate.dylib", @"/Library/TweakInject",
        @"/Library/MobileSubstrate/MobileSubstrate.dylib", @"Library/MobileSubstrate/MobileSubstrate.dylib",
        @"/Library/MobileSubstrate/DynamicLibraries/LiveClock.plist", @"/Library/MobileSubstrate/DynamicLibraries/Veency.plist",
        @"/System/Library/LaunchDaemons/com.ikey.bbot.plist", @"/System/Library/LaunchDaemons/com.saurik.Cydia.Startup.plist", @"/System/Library/CoreServices/SystemVersion.plist",
        @"/private/var/mobile/Library/SBSettings/Themes", @"/private/var/lib/cydia",
        @"/private/var/tmp/cydia.log", @"/private/var/log/syslog",
        @"/private/var/cache/apt/", @"/private/var/lib/apt",
        @"/private/var/Users/", @"/private/var/stash",
        @"/usr/lib/libjailbreak.dylib", @"/usr/lib/libz.dylib",
        @"/usr/lib/system/introspectionNSZombieEnabled",
        @"/usr/lib/dyld",
        @"/jb/amfid_payload.dylib", @"/jb/libjailbreak.dylib",
        @"/jb/jailbreakd.plist", @"/jb/offsets.plist",
        @"/jb/lzma",
        @"/hmd_tmp_file",
        @"/etc/ssh/sshd_config", @"/etc/apt/undecimus/undecimus.list",
        @"/etc/apt/sources.list.d/sileo.sources", @"/etc/apt/sources.list.d/electra.list",
        @"/etc/apt", @"/etc/ssl/certs", @"/etc/ssl/cert.pem",
        @"/bin/sh", @"/bin/bash",
    ];
    %init;
    TTK_SetupGlobalCrashLogger();
    dispatch_async(dispatch_get_main_queue(), ^{
        [[BHTRefreshRateManager sharedManager] updateRefreshRate];
        [BHIManager syncWithTikTokLanguageIfNeeded];
    });
    [[NSNotificationCenter defaultCenter] addObserverForName:@"ALPLocalizationsLanguageChangedNotification" object:nil queue:nil usingBlock:^(NSNotification * _Nonnull note) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [BHIManager handleTikTokLanguageDidChange];
        });
    }];
    [[NSNotificationCenter defaultCenter] addObserverForName:@"localizationsLanguageChangedNotificationName" object:nil queue:nil usingBlock:^(NSNotification * _Nonnull note) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [BHIManager handleTikTokLanguageDidChange];
        });
    }];
    [[NSNotificationCenter defaultCenter] addObserverForName:@"AWEContentLanguageDidChangedNotification" object:nil queue:nil usingBlock:^(NSNotification * _Nonnull note) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [BHIManager handleTikTokLanguageDidChange];
        });
    }];
    [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:nil usingBlock:^(NSNotification * _Nonnull note) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [BHIManager syncWithTikTokLanguageIfNeeded];
        });
    }];
    [[NSNotificationCenter defaultCenter] addObserverForName:@"TweakiTokLanguageDidChangeNotification" object:nil queue:nil usingBlock:^(NSNotification * _Nonnull note) {
        dispatch_async(dispatch_get_main_queue(), ^{
            reloadTikTokSettingsTables();
        });
    }];
    [[NSNotificationCenter defaultCenter] addObserverForName:@"TweakiTokSettingsDidDismissNotification" object:nil queue:nil usingBlock:^(NSNotification * _Nonnull note) {
        dispatch_async(dispatch_get_main_queue(), ^{
            reloadTikTokSettingsTables();
        });
    }];
}

static inline BOOL isTikTokLiveAudienceRoomVC(UIViewController *vc) {
    if (!vc) return NO;
    NSString *cls = NSStringFromClass([vc class]);
    return [cls isEqualToString:@"IESLiveMTAudienceViewController"] ||
           [cls isEqualToString:@"IESLiveAudienceViewController"] ||
           [cls isEqualToString:@"TTKLiveAudienceContainerViewController"] ||
           [cls isEqualToString:@"IESLiveRoomSlideViewController"];
}

%hook UIViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    if ([BHIManager liveRecordButton] && isTikTokLiveAudienceRoomVC(self)) {
        [[BHTLiveRecorder shared] attachToViewController:self];
    }
}
- (void)viewDidLayoutSubviews {
    %orig;
    if ([BHIManager liveRecordButton] && [BHTLiveRecorder shared].currentLiveVC == self) {
        [[BHTLiveRecorder shared] updateButtonFrameForViewController:self];
    }
}
- (void)viewWillDisappear:(BOOL)animated {
    %orig;
    if ([BHTLiveRecorder shared].currentLiveVC == self) {
        [[BHTLiveRecorder shared] detachFromViewController:self];
    }
}
%end
