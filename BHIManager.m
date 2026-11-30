#import "BHIManager.h"
#import "TikTokHeaders.h"

@implementation BHIManager
+ (instancetype)sharedManager {
    static BHIManager *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[BHIManager alloc] init];
    });
    return shared;
}

- (void)image:(UIImage *)image didFinishSavingWithError:(NSError *)error contextInfo:(void *)contextInfo {
    dispatch_async(dispatch_get_main_queue(), ^{
        Class toastCls = NSClassFromString(@"AWEToast");
        if (error == nil) {
            NSLog(@"[TweakiTok] Photo saved to Camera Roll successfully.");
            if ([toastCls respondsToSelector:@selector(showSuccess:)]) {
                [toastCls showSuccess:[BHIManager isTurkish] ? @"Fotoğraf Kaydedildi" : @"Photo Saved"];
            }
        } else {
            NSLog(@"[TweakiTok] Error saving photo to Camera Roll: %@", error);
            if ([toastCls respondsToSelector:@selector(showError:)]) {
                [toastCls showError:[BHIManager isTurkish] ? @"Fotoğraf Kaydedilemedi" : @"Failed to Save Photo"];
            }
        }
    });
}
+ (BOOL)hideAds {
    if ([[NSUserDefaults standardUserDefaults] objectForKey:@"hide_ads"] == nil) {
        return YES;
    }
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"hide_ads"];
}
+ (BOOL)downloadCoverImage {
    if ([[NSUserDefaults standardUserDefaults] objectForKey:@"download_cover_image"] == nil) {
        return YES;
    }
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"download_cover_image"];
}
+ (BOOL)downloadCommentStickers {
    if ([[NSUserDefaults standardUserDefaults] objectForKey:@"download_comment_stickers"] == nil) {
        return YES;
    }
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"download_comment_stickers"];
}
+ (BOOL)downloadStory {
    if ([[NSUserDefaults standardUserDefaults] objectForKey:@"download_story"] == nil) {
        return YES;
    }
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"download_story"];
}
+ (BOOL)liveRecordButton {
    if ([[NSUserDefaults standardUserDefaults] objectForKey:@"live_record_button"] == nil) {
        return YES;
    }
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"live_record_button"];
}
+ (BOOL)downloadButton {
    if ([[NSUserDefaults standardUserDefaults] objectForKey:@"download_button"] == nil) {
        return YES;
    }
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"download_button"];
}
+ (BOOL)shareSheet {
     return [[NSUserDefaults standardUserDefaults] boolForKey:@"share_sheet"];
}
+ (BOOL)removeWatermark {
    if ([[NSUserDefaults standardUserDefaults] objectForKey:@"remove_watermark"] == nil) {
        return YES;
    }
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"remove_watermark"];
}
+ (BOOL)hideElementButton {
    if ([[NSUserDefaults standardUserDefaults] objectForKey:@"remove_elements_button"] == nil) {
        return YES;
    }
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"remove_elements_button"];
}
+ (BOOL)uploadRegion {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"upload_region"];
}
+ (BOOL)autoPlay {
    return NO;
}
+ (BOOL)stopPlay {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"stop_play"];
}
+ (BOOL)progressBar {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"show_porgress_bar"];
}
+ (BOOL)transparentCommnet {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"transparent_commnet"];
}
+ (BOOL)showUsername {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"show_username"];
}
+ (BOOL)disablePullToRefresh {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"pull_to_refresh"];
}
+ (BOOL)disableUnsensitive {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"disable_unsensitive"];
}
+ (BOOL)disableWarnings {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"disable_warnings"];
}
+ (BOOL)disableLive {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"disable_live"];
}
+ (BOOL)skipRecommendations {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"skip_recommnedations"];
}
+ (BOOL)likeConfirmation {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"like_confirm"];
}
+ (BOOL)likeCommentConfirmation {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"like_comment_confirm"];
}
+ (BOOL)dislikeCommentConfirmation {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"dislike_comment_confirm"];
}
+ (BOOL)followConfirmation {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"follow_confirm"];
}
+ (BOOL)followStatusBadge {
    if ([[NSUserDefaults standardUserDefaults] objectForKey:@"follow_status_badge"] == nil) {
        return YES;
    }
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"follow_status_badge"];
}
+ (BOOL)profileSave {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"save_profile"];
}
+ (BOOL)profileCopy {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"copy_profile_information"];
}
+ (BOOL)profileVideoCount {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"uploaded_videos"];
}
+ (BOOL)alwaysOpenSafari {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"openInBrowser"];
}
+ (BOOL)regionChangingEnabled {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"en_region"];
}
+ (BOOL)speedEnabled {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"playback_en"];
}
+ (BOOL)liveActionEnabled {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"en_livefunc"];
}
+ (NSNumber *)selectedLiveAction {
    return [[NSUserDefaults standardUserDefaults] objectForKey:@"live_action"];
}
+ (NSNumber *)selectedSpeed {
    NSNumber *speed = [[NSUserDefaults standardUserDefaults] objectForKey:@"playback_speed"];
    if (speed == nil) {
        return @2.0;
    }
    return speed;
}
+ (BOOL)videoLikeCount {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"video_like_count"];
}
+ (BOOL)videoUploadDate {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"video_upload_date"];
}
+ (NSDictionary *)selectedRegion {
    return [[NSUserDefaults standardUserDefaults] dictionaryForKey:@"region"];
}
+ (BOOL)fakeChangesEnabled {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"en_fake"];
}
+ (BOOL)fakeVerified {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"fake_verify"];
}
+ (BOOL)extendedBio {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"extended_bio"];
}
+ (BOOL)extendedComment {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"extendedComment"];
}
+ (BOOL)autoTranslateComments {
    if ([[NSUserDefaults standardUserDefaults] objectForKey:@"auto_translate_comments"] == nil) {
        return YES;
    }
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"auto_translate_comments"];
}
+ (BOOL)uploadHD {
    if ([[NSUserDefaults standardUserDefaults] objectForKey:@"upload_hd"] == nil) {
        return YES;
    }
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"upload_hd"];
}
+ (BOOL)appLock {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"padlock"];
}
+ (BOOL)disableScreenshotDetection {
    if ([[NSUserDefaults standardUserDefaults] objectForKey:@"disable_screenshot_detection"] == nil) {
        return YES;
    }
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"disable_screenshot_detection"];
}
+ (BOOL)disableScreenCaptureDetection {
    return [self disableScreenshotDetection];
}
+ (BOOL)disableTelemetry {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"disable_telemetry"];
}
+ (BOOL)alwaysShowPublishDate {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"always_show_publish_date"];
}
+ (BOOL)copyCommentWithoutUsername {
    if ([[NSUserDefaults standardUserDefaults] objectForKey:@"copy_comment_without_username"] == nil) {
        return YES;
    }
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"copy_comment_without_username"];
}
+ (BOOL)rememberClearDisplay {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"remember_clear_display"];
}
+ (BOOL)resumeVideoPlayback {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"resume_video_playback"];
}
+ (BOOL)keepRefreshRate {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"keep_refresh_rate"];
}
+ (BOOL)ghostReadReceipts {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"ghost_read_receipts"];
}
+ (BOOL)ghostTyping {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"ghost_typing"];
}
+ (BOOL)sanitizeLinks {
    if ([[NSUserDefaults standardUserDefaults] objectForKey:@"sanitize_links"] == nil) {
        return YES;
    }
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"sanitize_links"];
}
+ (BOOL)developerMode {
    if ([[NSUserDefaults standardUserDefaults] objectForKey:@"developer_mode"] == nil) {
        return NO;
    }
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"developer_mode"];
}
+ (BOOL)showRegionChangeOption {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"show_region_change_option"];
}
+ (void)cleanCache {
    NSArray <NSURL *> *DocumentFiles = [[NSFileManager defaultManager] contentsOfDirectoryAtURL:[NSURL fileURLWithPath:NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, true).firstObject] includingPropertiesForKeys:@[] options:NSDirectoryEnumerationSkipsHiddenFiles error:nil];
    
    for (NSURL *file in DocumentFiles) {
        if ([file.pathExtension.lowercaseString isEqualToString:@"mp4"]) {
            [[NSFileManager defaultManager] removeItemAtURL:file error:nil];
        }
        if ([file.pathExtension.lowercaseString isEqualToString:@"png"]) {
            [[NSFileManager defaultManager] removeItemAtURL:file error:nil];
        }
        if ([file.pathExtension.lowercaseString isEqualToString:@"jpeg"]) {
            [[NSFileManager defaultManager] removeItemAtURL:file error:nil];
        }
        if ([file.pathExtension.lowercaseString isEqualToString:@"mp3"]) {
            [[NSFileManager defaultManager] removeItemAtURL:file error:nil];
        }
        if ([file.pathExtension.lowercaseString isEqualToString:@"m4a"]) {
            [[NSFileManager defaultManager] removeItemAtURL:file error:nil];
        }
    }
    
    NSArray <NSURL *> *TempFiles = [[NSFileManager defaultManager] contentsOfDirectoryAtURL:[NSURL fileURLWithPath:NSTemporaryDirectory()] includingPropertiesForKeys:@[] options:NSDirectoryEnumerationSkipsHiddenFiles error:nil];
    
    for (NSURL *file in TempFiles) {
        if ([file.pathExtension.lowercaseString isEqualToString:@"mp4"]) {
            [[NSFileManager defaultManager] removeItemAtURL:file error:nil];
        }
        if ([file.pathExtension.lowercaseString isEqualToString:@"mov"]) {
            [[NSFileManager defaultManager] removeItemAtURL:file error:nil];
        }
        if ([file.pathExtension.lowercaseString isEqualToString:@"tmp"]) {
            [[NSFileManager defaultManager] removeItemAtURL:file error:nil];
        }
        if ([file.pathExtension.lowercaseString isEqualToString:@"png"]) {
            [[NSFileManager defaultManager] removeItemAtURL:file error:nil];
        }
        if ([file.pathExtension.lowercaseString isEqualToString:@"jpeg"]) {
            [[NSFileManager defaultManager] removeItemAtURL:file error:nil];
        }
        if ([file.pathExtension.lowercaseString isEqualToString:@"mp3"]) {
            [[NSFileManager defaultManager] removeItemAtURL:file error:nil];
        }
        if ([file.pathExtension.lowercaseString isEqualToString:@"m4a"]) {
            [[NSFileManager defaultManager] removeItemAtURL:file error:nil];
        }
        if ([file hasDirectoryPath]) {
            if ([BHIManager isEmpty:file]) {
                [[NSFileManager defaultManager] removeItemAtURL:file error:nil];
            }
        }
    }
}
+ (BOOL)isEmpty:(NSURL *)url {
    NSArray *FolderFiles = [[NSFileManager defaultManager] contentsOfDirectoryAtURL:url includingPropertiesForKeys:@[] options:NSDirectoryEnumerationSkipsHiddenFiles error:nil];
    if (FolderFiles.count == 0) {
        return true;
    } else {
        return false;
    }
}

+ (unsigned long long)directorySizeAtURL:(NSURL *)directoryURL {
    if (!directoryURL) return 0;
    NSFileManager *fm = [NSFileManager defaultManager];
    NSDirectoryEnumerator *enumerator = [fm enumeratorAtURL:directoryURL
                               includingPropertiesForKeys:@[NSURLIsRegularFileKey, NSURLTotalFileAllocatedSizeKey, NSURLFileSizeKey]
                                                  options:0
                                             errorHandler:^BOOL(NSURL *url, NSError *error) {
        return YES;
    }];
    unsigned long long totalSize = 0;
    for (NSURL *fileURL in enumerator) {
        NSNumber *isRegularFile = nil;
        if (![fileURL getResourceValue:&isRegularFile forKey:NSURLIsRegularFileKey error:nil] || !isRegularFile.boolValue) {
            continue;
        }
        NSNumber *fileSize = nil;
        if (![fileURL getResourceValue:&fileSize forKey:NSURLTotalFileAllocatedSizeKey error:nil] || !fileSize) {
            [fileURL getResourceValue:&fileSize forKey:NSURLFileSizeKey error:nil];
        }
        totalSize += fileSize.unsignedLongLongValue;
    }
    return totalSize;
}

+ (NSArray<NSURL *> *)appCacheDirectories {
    NSMutableArray<NSURL *> *dirs = [NSMutableArray array];
    NSString *cachesPath = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject;
    if (cachesPath.length > 0) {
        [dirs addObject:[NSURL fileURLWithPath:cachesPath]];
    }
    NSString *tmpPath = NSTemporaryDirectory();
    if (tmpPath.length > 0) {
        [dirs addObject:[NSURL fileURLWithPath:tmpPath]];
    }
    return dirs;
}

+ (unsigned long long)totalAppCacheBytes {
    unsigned long long total = 0;
    for (NSURL *dirURL in [self appCacheDirectories]) {
        total += [self directorySizeAtURL:dirURL];
    }
    return total;
}

+ (NSString *)formatByteCount:(unsigned long long)bytes {
    NSByteCountFormatter *formatter = [[NSByteCountFormatter alloc] init];
    formatter.countStyle = NSByteCountFormatterCountStyleFile;
    formatter.allowedUnits = NSByteCountFormatterUseBytes | NSByteCountFormatterUseKB | NSByteCountFormatterUseMB | NSByteCountFormatterUseGB;
    return [formatter stringFromByteCount:(long long)bytes];
}

+ (void)calculateAppCacheSizeWithCompletion:(void (^)(unsigned long long totalBytes, NSString *formattedSize))completion {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        unsigned long long total = [self totalAppCacheBytes];
        NSString *formatted = [self formatByteCount:total];
        if (completion) {
            dispatch_async(dispatch_get_main_queue(), ^{
                completion(total, formatted);
            });
        }
    });
}

+ (void)clearAppCacheWithCompletion:(void (^)(unsigned long long freedBytes, NSString *formattedRemainingSize))completion {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        unsigned long long beforeBytes = [self totalAppCacheBytes];
        NSFileManager *fm = [NSFileManager defaultManager];
        for (NSURL *dirURL in [self appCacheDirectories]) {
            NSArray<NSURL *> *contents = [fm contentsOfDirectoryAtURL:dirURL
                                          includingPropertiesForKeys:nil
                                                             options:0
                                                               error:nil];
            for (NSURL *itemURL in contents) {
                [fm removeItemAtURL:itemURL error:nil];
            }
        }
        [self cleanCache];
        [[NSURLCache sharedURLCache] removeAllCachedResponses];
        
        unsigned long long afterBytes = [self totalAppCacheBytes];
        unsigned long long freed = (beforeBytes > afterBytes) ? (beforeBytes - afterBytes) : 0;
        NSString *formattedRemaining = [self formatByteCount:afterBytes];
        if (completion) {
            dispatch_async(dispatch_get_main_queue(), ^{
                completion(freed, formattedRemaining);
            });
        }
    });
}
+ (void)showSaveVC:(id)item {
    UIActivityViewController *acVC = [[UIActivityViewController alloc] initWithActivityItems:item applicationActivities:nil];
    if (is_iPad()) {
        acVC.popoverPresentationController.sourceView = topMostController().view;
        acVC.popoverPresentationController.sourceRect = CGRectMake(topMostController().view.bounds.size.width / 2.0, topMostController().view.bounds.size.height / 2.0, 1.0, 1.0);
    }
    [topMostController() presentViewController:acVC animated:true completion:nil];
}
+ (void)saveMedia:(id)newFilePath fileExtension:(id)fileextension {
    NSArray *imageExtensions = @[@"png", @"jpg", @"jpeg", @"gif", @"tiff", @"bmp", @"heif", @"heic", @"svg", @"webp"];
    NSArray *videoExtensions = @[@"mp4", @"mov", @"avi", @"mkv", @"wmv", @"flv", @"webm"];
    NSString *ext = [fileextension lowercaseString];

    NSURL *fileURL = nil;
    NSString *filePath = nil;
    if ([newFilePath isKindOfClass:[NSURL class]]) {
        fileURL = (NSURL *)newFilePath;
        filePath = [fileURL path];
    } else if ([newFilePath isKindOfClass:[NSString class]]) {
        filePath = (NSString *)newFilePath;
        fileURL = [NSURL fileURLWithPath:filePath];
    }

    if (!fileURL && !filePath) {
        NSLog(@"[TweakiTok] saveMedia: invalid path");
        return;
    }

    void (^showResultToast)(BOOL, BOOL) = ^(BOOL success, BOOL isVideo) {
        dispatch_async(dispatch_get_main_queue(), ^{
            Class toastCls = NSClassFromString(@"AWEToast");
            if (success) {
                NSString *msg = isVideo ? 
                    ([BHIManager isTurkish] ? @"Video Kaydedildi" : @"Video Saved") :
                    ([BHIManager isTurkish] ? @"Fotoğraf Kaydedildi" : @"Photo Saved");
                if ([toastCls respondsToSelector:@selector(showSuccess:)]) {
                    [toastCls showSuccess:msg];
                }
            } else {
                NSString *msg = isVideo ?
                    ([BHIManager isTurkish] ? @"Video Kaydedilemedi" : @"Failed to Save Video") :
                    ([BHIManager isTurkish] ? @"Fotoğraf Kaydedilemedi" : @"Failed to Save Photo");
                if ([toastCls respondsToSelector:@selector(showError:)]) {
                    [toastCls showError:msg];
                }
            }
        });
    };

    if ([imageExtensions containsObject:ext]) {
        NSData *data = nil;
        if (filePath) {
            data = [NSData dataWithContentsOfFile:filePath];
        }
        if (!data && fileURL) {
            data = [NSData dataWithContentsOfURL:fileURL];
        }

        UIImage *image = nil;
        if (data && data.length > 0) {
            image = [UIImage imageWithData:data];
        }
        if (!image && filePath) {
            image = [UIImage imageWithContentsOfFile:filePath];
        }

        NSData *jpegData = image ? UIImageJPEGRepresentation(image, 1.0) : data;
        [PHPhotoLibrary requestAuthorization:^(PHAuthorizationStatus status) {
            if (status == PHAuthorizationStatusAuthorized || status == PHAuthorizationStatusLimited) {
                [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
                    if (jpegData && jpegData.length > 0) {
                        PHAssetCreationRequest *req = [PHAssetCreationRequest creationRequestForAsset];
                        [req addResourceWithType:PHAssetResourceTypePhoto data:jpegData options:nil];
                    } else if (fileURL) {
                        PHAssetResourceCreationOptions *options = [[PHAssetResourceCreationOptions alloc] init];
                        [[PHAssetCreationRequest creationRequestForAsset] addResourceWithType:PHAssetResourceTypePhoto fileURL:fileURL options:options];
                    }
                } completionHandler:^(BOOL success, NSError * _Nullable error) {
                    showResultToast(success, NO);
                }];
            } else {
                if (image) {
                    dispatch_async(dispatch_get_main_queue(), ^{
                        UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil);
                    });
                    showResultToast(YES, NO);
                } else {
                    showResultToast(NO, NO);
                }
            }
        }];
        return;
    }

    if ([videoExtensions containsObject:ext] && fileURL) {
        // Ensure the file on disk has an mp4 extension so PhotoKit doesn't reject it
        NSString *currentExt = [fileURL.pathExtension lowercaseString];
        if (![videoExtensions containsObject:currentExt]) {
            NSString *newPath = [[filePath stringByDeletingPathExtension] stringByAppendingPathExtension:@"mp4"];
            [[NSFileManager defaultManager] moveItemAtPath:filePath toPath:newPath error:nil];
            filePath = newPath;
            fileURL = [NSURL fileURLWithPath:newPath];
        }

        [PHPhotoLibrary requestAuthorization:^(PHAuthorizationStatus status) {
            if (status == PHAuthorizationStatusAuthorized || status == PHAuthorizationStatusLimited) {
                [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
                    PHAssetResourceCreationOptions *options = [[PHAssetResourceCreationOptions alloc] init];
                    options.shouldMoveFile = NO;
                    [[PHAssetCreationRequest creationRequestForAsset] addResourceWithType:PHAssetResourceTypeVideo fileURL:fileURL options:options];
                } completionHandler:^(BOOL success, NSError * _Nullable error) {
                    if (success) {
                        showResultToast(YES, YES);
                    } else {
                        dispatch_async(dispatch_get_main_queue(), ^{
                            if (UIVideoAtPathIsCompatibleWithSavedPhotosAlbum(filePath)) {
                                UISaveVideoAtPathToSavedPhotosAlbum(filePath, nil, nil, nil);
                                showResultToast(YES, YES);
                            } else {
                                showResultToast(NO, YES);
                            }
                        });
                    }
                }];
            } else {
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (UIVideoAtPathIsCompatibleWithSavedPhotosAlbum(filePath)) {
                        UISaveVideoAtPathToSavedPhotosAlbum(filePath, nil, nil, nil);
                        showResultToast(YES, YES);
                    } else {
                        showResultToast(NO, YES);
                    }
                });
            }
        }];
        return;
    }
}

+ (NSString *)getDownloadingPersent:(float)per {
    NSNumberFormatter *numberFormatter = [[NSNumberFormatter alloc] init];
    [numberFormatter setNumberStyle:NSNumberFormatterPercentStyle];
    NSNumber *number = [NSNumber numberWithFloat:per];
    return [numberFormatter stringFromNumber:number];
}
+ (NSNumber *)offlineVideosLimit {
    return [[NSUserDefaults standardUserDefaults] objectForKey:@"offline_videos_limit"];
}
+ (NSDictionary *)abOverrides {
    return [[NSUserDefaults standardUserDefaults] dictionaryForKey:@"ab_overrides"];
}
+ (NSString *)tiktokLanguage {
    // 1. Check TikTok's ALPLocalizationsManager at runtime if available
    Class alpCls = NSClassFromString(@"ALPLocalizationsManager");
    if (alpCls) {
        if ([alpCls respondsToSelector:@selector(currentLanguage)]) {
            #pragma clang diagnostic push
            #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
            id langObj = [alpCls performSelector:@selector(currentLanguage)];
            #pragma clang diagnostic pop
            if ([langObj isKindOfClass:[NSString class]] && [(NSString *)langObj length] >= 2) {
                return [(NSString *)langObj lowercaseString];
            } else if (langObj && [langObj respondsToSelector:@selector(languageCode)]) {
                #pragma clang diagnostic push
                #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
                id code = [langObj performSelector:@selector(languageCode)];
                #pragma clang diagnostic pop
                if ([code isKindOfClass:[NSString class]] && [(NSString *)code length] >= 2) {
                    return [(NSString *)code lowercaseString];
                }
            } else if (langObj && [langObj respondsToSelector:@selector(locale)]) {
                #pragma clang diagnostic push
                #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
                id loc = [langObj performSelector:@selector(locale)];
                #pragma clang diagnostic pop
                if ([loc isKindOfClass:[NSString class]] && [(NSString *)loc length] >= 2) {
                    return [(NSString *)loc lowercaseString];
                }
            }
        }
    }

    Class aweLangCls = NSClassFromString(@"AWELanguageManager");
    if (aweLangCls) {
        if ([aweLangCls respondsToSelector:@selector(currentLanguageCode)]) {
            #pragma clang diagnostic push
            #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
            id code = [aweLangCls performSelector:@selector(currentLanguageCode)];
            #pragma clang diagnostic pop
            if ([code isKindOfClass:[NSString class]] && [(NSString *)code length] >= 2) {
                return [(NSString *)code lowercaseString];
            }
        }
        if ([aweLangCls respondsToSelector:@selector(currentLanguage)]) {
            #pragma clang diagnostic push
            #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
            id code = [aweLangCls performSelector:@selector(currentLanguage)];
            #pragma clang diagnostic pop
            if ([code isKindOfClass:[NSString class]] && [(NSString *)code length] >= 2) {
                return [(NSString *)code lowercaseString];
            }
        }
    }

    // 2. TikTok ALPLocalizationsManager keys in NSUserDefaults
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSString *alpLocale = [defaults stringForKey:@"ALPLocalizationsManagerPreferedLocaleKey"];
    if (alpLocale && alpLocale.length >= 2) {
        return [alpLocale lowercaseString];
    }
    NSString *alpLang = [defaults stringForKey:@"ALPLocalizationsManagerPreferedLanguageKey"];
    if (alpLang && alpLang.length >= 2) {
        return [alpLang lowercaseString];
    }
    
    // 3. AppleLanguages array (standard iOS per-app language setting)
    id appleLangs = [defaults objectForKey:@"AppleLanguages"];
    if ([appleLangs isKindOfClass:[NSArray class]] && [(NSArray *)appleLangs count] > 0) {
        NSString *first = [(NSArray *)appleLangs firstObject];
        if ([first isKindOfClass:[NSString class]] && first.length >= 2) {
            return [first lowercaseString];
        }
    }

    // 4. NSBundle mainBundle preferred localizations (returns bundle's active language)
    NSArray *bundleLocales = [[NSBundle mainBundle] preferredLocalizations];
    if (bundleLocales.count > 0) {
        NSString *first = [bundleLocales firstObject];
        if (first && first.length >= 2) {
            return [first lowercaseString];
        }
    }

    // 5. Other TikTok / ByteDance keys
    NSString *fGlobal = [defaults stringForKey:@"f_global_app_language"];
    if (fGlobal && fGlobal.length >= 2) {
        return [fGlobal lowercaseString];
    }
    NSString *fGlobal2 = [defaults stringForKey:@"f_global_language"];
    if (fGlobal2 && fGlobal2.length >= 2) {
        return [fGlobal2 lowercaseString];
    }
    NSString *appLang = [defaults stringForKey:@"current_i18n_language"];
    if (appLang && appLang.length >= 2) {
        return [appLang lowercaseString];
    }
    NSString *appLang2 = [defaults stringForKey:@"app_language"];
    if (appLang2 && appLang2.length >= 2) {
        return [appLang2 lowercaseString];
    }
    NSString *appLang3 = [defaults stringForKey:@"kTYLanguageKey"];
    if (appLang3 && appLang3.length >= 2) {
        return [appLang3 lowercaseString];
    }

    // 6. Device system preferred languages fallback
    NSArray *languages = [NSLocale preferredLanguages];
    if (languages.count > 0) {
        return [[languages firstObject] lowercaseString];
    }
    return @"en";
}

+ (BOOL)isTikTokLanguageTurkish {
    NSString *lang = [self tiktokLanguage];
    return [lang hasPrefix:@"tr"];
}

+ (NSString *)effectiveTikTokLanguage {
    return [self isTikTokLanguageTurkish] ? @"tr" : @"en";
}

+ (void)syncWithTikTokLanguageIfNeeded {
    NSString *currentTTLang = [self effectiveTikTokLanguage];
    NSString *lastTTLang = [[NSUserDefaults standardUserDefaults] stringForKey:@"tweakiktok_last_tiktok_language"];
    BOOL manuallySet = [[NSUserDefaults standardUserDefaults] boolForKey:@"tweakiktok_language_manually_set"];
    
    if (!lastTTLang || lastTTLang.length == 0) {
        [[NSUserDefaults standardUserDefaults] setObject:currentTTLang forKey:@"tweakiktok_last_tiktok_language"];
        if (!manuallySet) {
            [[NSUserDefaults standardUserDefaults] setObject:currentTTLang forKey:@"tweakiktok_language"];
        }
        [[NSUserDefaults standardUserDefaults] synchronize];
        return;
    }
    
    // If TikTok's language has actually changed in TikTok settings (e.g. from "tr" to "en" or vice versa)
    if (![currentTTLang isEqualToString:lastTTLang]) {
        [[NSUserDefaults standardUserDefaults] setObject:currentTTLang forKey:@"tweakiktok_last_tiktok_language"];
        [[NSUserDefaults standardUserDefaults] setObject:currentTTLang forKey:@"tweakiktok_language"];
        [[NSUserDefaults standardUserDefaults] setBool:NO forKey:@"tweakiktok_language_manually_set"];
        [[NSUserDefaults standardUserDefaults] synchronize];
        [[NSNotificationCenter defaultCenter] postNotificationName:@"TweakiTokLanguageDidChangeNotification" object:currentTTLang];
    }
}

+ (void)handleTikTokLanguageDidChange {
    dispatch_async(dispatch_get_main_queue(), ^{
        NSString *currentTTLang = [self effectiveTikTokLanguage];
        NSString *lastTTLang = [[NSUserDefaults standardUserDefaults] stringForKey:@"tweakiktok_last_tiktok_language"];
        if (![currentTTLang isEqualToString:lastTTLang]) {
            [[NSUserDefaults standardUserDefaults] setObject:currentTTLang forKey:@"tweakiktok_last_tiktok_language"];
            [[NSUserDefaults standardUserDefaults] setObject:currentTTLang forKey:@"tweakiktok_language"];
            [[NSUserDefaults standardUserDefaults] setBool:NO forKey:@"tweakiktok_language_manually_set"];
            [[NSUserDefaults standardUserDefaults] synchronize];
            [[NSNotificationCenter defaultCenter] postNotificationName:@"TweakiTokLanguageDidChangeNotification" object:currentTTLang];
        }
    });
}

+ (NSString *)currentLanguage {
    NSString *lang = [[NSUserDefaults standardUserDefaults] stringForKey:@"tweakiktok_language"];
    if (lang && lang.length > 0) {
        return lang;
    }
    return [self effectiveTikTokLanguage];
}

+ (void)setLanguage:(NSString *)lang {
    if (!lang || lang.length == 0) lang = @"en";
    [[NSUserDefaults standardUserDefaults] setObject:lang forKey:@"tweakiktok_language"];
    [[NSUserDefaults standardUserDefaults] setBool:YES forKey:@"tweakiktok_language_manually_set"];
    NSString *currentTTLang = [self effectiveTikTokLanguage];
    [[NSUserDefaults standardUserDefaults] setObject:currentTTLang forKey:@"tweakiktok_last_tiktok_language"];
    [[NSUserDefaults standardUserDefaults] synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"TweakiTokLanguageDidChangeNotification" object:lang];
}

+ (BOOL)isTurkish {
    return [[self currentLanguage] isEqualToString:@"tr"];
}

+ (NSString *)localizedString:(NSString *)en tr:(NSString *)tr {
    return [self isTurkish] ? tr : en;
}

+ (void)showRestartNotification {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindow *window = nil;
        for (UIWindowScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if ([scene isKindOfClass:[UIWindowScene class]] && scene.activationState == UISceneActivationStateForegroundActive) {
                for (UIWindow *w in scene.windows) {
                    if (w.isKeyWindow) {
                        window = w;
                        break;
                    }
                }
                if (window) break;
            }
        }
        if (!window) {
            window = [UIApplication sharedApplication].keyWindow;
        }
        if (!window) return;

        static const NSInteger kToastTag = 889988;
        UIView *existing = [window viewWithTag:kToastTag];
        if (existing) {
            [NSObject cancelPreviousPerformRequestsWithTarget:[BHIManager class] selector:@selector(dismissRestartNotification:) object:existing];
            [existing removeFromSuperview];
        }

        BOOL tr = [BHIManager isTurkish];
        NSString *text = tr ? @"Uygulamayı yeniden başlatın" : @"Restart the app";

        UIVisualEffectView *toast = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial]];
        toast.tag = kToastTag;
        toast.translatesAutoresizingMaskIntoConstraints = NO;
        toast.layer.cornerRadius = 22.0;
        toast.layer.masksToBounds = YES;
        toast.layer.borderWidth = 0.5;
        toast.layer.borderColor = [UIColor separatorColor].CGColor;
        toast.alpha = 0.0;
        toast.transform = CGAffineTransformMakeTranslation(0, 15);

        UIImageView *iconView = [[UIImageView alloc] init];
        iconView.translatesAutoresizingMaskIntoConstraints = NO;
        UIImageSymbolConfiguration *config = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIImageSymbolWeightSemibold];
        iconView.image = [UIImage systemImageNamed:@"arrow.clockwise" withConfiguration:config];
        iconView.tintColor = [UIColor labelColor];
        iconView.contentMode = UIViewContentModeScaleAspectFit;

        UILabel *label = [[UILabel alloc] init];
        label.translatesAutoresizingMaskIntoConstraints = NO;
        label.text = text;
        label.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
        label.textColor = [UIColor labelColor];
        label.textAlignment = NSTextAlignmentCenter;

        [toast.contentView addSubview:iconView];
        [toast.contentView addSubview:label];
        [window addSubview:toast];

        [NSLayoutConstraint activateConstraints:@[
            [toast.centerXAnchor constraintEqualToAnchor:window.centerXAnchor],
            [toast.bottomAnchor constraintEqualToAnchor:window.safeAreaLayoutGuide.bottomAnchor constant:-20],
            [toast.heightAnchor constraintEqualToConstant:44],

            [iconView.leadingAnchor constraintEqualToAnchor:toast.contentView.leadingAnchor constant:16],
            [iconView.centerYAnchor constraintEqualToAnchor:toast.contentView.centerYAnchor],
            [iconView.widthAnchor constraintEqualToConstant:18],
            [iconView.heightAnchor constraintEqualToConstant:18],

            [label.leadingAnchor constraintEqualToAnchor:iconView.trailingAnchor constant:8],
            [label.trailingAnchor constraintEqualToAnchor:toast.contentView.trailingAnchor constant:-18],
            [label.centerYAnchor constraintEqualToAnchor:toast.contentView.centerYAnchor],
        ]];

        [UIView animateWithDuration:0.3 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
            toast.alpha = 1.0;
            toast.transform = CGAffineTransformIdentity;
        } completion:nil];

        [[BHIManager class] performSelector:@selector(dismissRestartNotification:) withObject:toast afterDelay:3.0];
    });
}

+ (void)dismissRestartNotification:(UIView *)toast {
    if (!toast) return;
    [UIView animateWithDuration:0.3 delay:0 options:UIViewAnimationOptionCurveEaseIn animations:^{
        toast.alpha = 0.0;
        toast.transform = CGAffineTransformMakeTranslation(0, 15);
    } completion:^(BOOL finished) {
        [toast removeFromSuperview];
    }];
}

+ (void)resetToDefaults {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    
    // Feed Defaults
    [defaults setBool:YES forKey:@"hide_ads"];
    [defaults setBool:YES forKey:@"download_button"];
    [defaults setBool:NO forKey:@"share_sheet"];
    [defaults setBool:YES forKey:@"remove_watermark"];
    [defaults setBool:YES forKey:@"remove_elements_button"];
    [defaults setBool:NO forKey:@"stop_play"];
    [defaults setBool:YES forKey:@"show_porgress_bar"];
    [defaults setBool:NO forKey:@"transparent_commnet"];
    [defaults setBool:NO forKey:@"show_username"];
    [defaults setBool:NO forKey:@"disable_unsensitive"];
    [defaults setBool:NO forKey:@"disable_warnings"];
    [defaults setBool:NO forKey:@"disable_live"];
    [defaults setBool:NO forKey:@"skip_recommnedations"];
    [defaults setBool:NO forKey:@"upload_region"];
    [defaults setBool:YES forKey:@"download_story"];
    [defaults setBool:YES forKey:@"live_record_button"];
    [defaults setBool:YES forKey:@"download_cover_image"];
    [defaults setBool:YES forKey:@"download_comment_stickers"];
    [defaults setBool:NO forKey:@"always_show_publish_date"];
    [defaults setBool:YES forKey:@"copy_comment_without_username"];
    [defaults setBool:NO forKey:@"remember_clear_display"];
    [defaults setBool:NO forKey:@"resume_video_playback"];
    [defaults setBool:NO forKey:@"keep_refresh_rate"];
    [defaults setBool:YES forKey:@"auto_translate_comments"];
    
    // Profile Defaults
    [defaults setBool:YES forKey:@"save_profile"];
    [defaults setBool:YES forKey:@"copy_profile_information"];
    [defaults setBool:NO forKey:@"video_like_count"];
    [defaults setBool:NO forKey:@"video_upload_date"];
    [defaults setBool:YES forKey:@"follow_status_badge"];
    
    // Confirm Defaults
    [defaults setBool:NO forKey:@"like_confirmation"];
    [defaults setBool:NO forKey:@"like_comment_confirmation"];
    [defaults setBool:NO forKey:@"dislike_comment_confirmation"];
    [defaults setBool:NO forKey:@"follow_confirmation"];
    
    // Other Defaults
    [defaults setBool:NO forKey:@"open_in_safari"];
    [defaults setBool:YES forKey:@"upload_hd"];
    [defaults setBool:YES forKey:@"extended_bio"];
    [defaults setBool:YES forKey:@"extendedComment"];
    [defaults setBool:NO forKey:@"app_lock"];
    [defaults setBool:NO forKey:@"fake_changes"];
    [defaults setBool:NO forKey:@"fake_verified"];
    [defaults removeObjectForKey:@"following_count"];
    [defaults removeObjectForKey:@"follower_count"];
    
    // Privacy Defaults
    [defaults setBool:NO forKey:@"ghost_read_receipts"];
    [defaults setBool:NO forKey:@"ghost_typing"];
    [defaults setBool:YES forKey:@"sanitize_links"];
    [defaults setBool:YES forKey:@"disable_screenshot_detection"];
    [defaults setBool:NO forKey:@"disable_telemetry"];
    
    // Playback Speed Defaults
    [defaults setBool:NO forKey:@"playback_en"];
    [defaults setObject:@(1.0) forKey:@"playback_speed"];
    
    // Offline Videos / Labs Defaults
    [defaults removeObjectForKey:@"offline_videos_limit"];
    [defaults removeObjectForKey:@"ab_overrides"];
    [defaults removeObjectForKey:@"tweakiktok_language_manually_set"];
    [defaults setBool:NO forKey:@"developer_mode"];
    
    // Language Defaults
    [defaults removeObjectForKey:@"tweakiktok_language"];
    [defaults removeObjectForKey:@"tweakiktok_last_tiktok_language"];
    [defaults removeObjectForKey:@"tweakiktok_language_customized"];
    
    [defaults synchronize];
    [self syncWithTikTokLanguageIfNeeded];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"TweakiTokRefreshRateDidChangeNotification" object:nil];
}

static NSMutableSet<NSString *> *s_registeredSettingKeys = nil;

+ (void)registerSettingKey:(NSString *)key {
    if (!key || ![key isKindOfClass:[NSString class]] || key.length == 0) return;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        s_registeredSettingKeys = [NSMutableSet set];
    });
    @synchronized (s_registeredSettingKeys) {
        [s_registeredSettingKeys addObject:key];
    }
}

+ (BOOL)isKnownBoolKey:(NSString *)key {
    static NSSet *nonBoolKeys = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        nonBoolKeys = [NSSet setWithObjects:
            @"following_count",
            @"follower_count",
            @"region",
            @"live_action",
            @"playback_speed",
            @"offline_videos_limit",
            @"ab_overrides",
            @"tweakiktok_language",
            @"tweakiktok_last_tiktok_language",
            nil];
    });
    return ![nonBoolKeys containsObject:key];
}

+ (BOOL)defaultBoolValueForKey:(NSString *)key {
    static NSSet *defaultsTrue = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        defaultsTrue = [NSSet setWithObjects:
            @"hide_ads",
            @"download_button",
            @"download_story",
            @"live_record_button",
            @"remove_watermark",
            @"upload_hd",
            @"download_cover_image",
            @"download_comment_stickers",
            @"follow_status_badge",
            @"show_porgress_bar",
            @"sanitize_links",
            @"disable_screenshot_detection",
            @"remove_elements_button",
            @"copy_comment_without_username",
            @"auto_translate_comments",
            @"save_profile",
            @"copy_profile_information",
            nil];
    });
    return [defaultsTrue containsObject:key];
}

+ (NSSet<NSString *> *)allSettingKeys {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        if (!s_registeredSettingKeys) {
            s_registeredSettingKeys = [NSMutableSet set];
        }
        NSArray *defaultKeys = @[
            @"hide_ads", @"download_button", @"share_sheet", @"remove_watermark",
            @"remove_elements_button", @"stop_play", @"show_porgress_bar", @"transparent_commnet",
            @"show_username", @"disable_unsensitive", @"disable_warnings", @"disable_live",
            @"skip_recommnedations", @"upload_region", @"download_story", @"live_record_button",
            @"download_cover_image", @"download_comment_stickers", @"always_show_publish_date", @"copy_comment_without_username",
            @"remember_clear_display", @"resume_video_playback", @"keep_refresh_rate",
            @"auto_translate_comments", @"save_profile", @"copy_profile_information",
            @"video_like_count", @"video_upload_date", @"follow_status_badge",
            @"like_confirmation", @"like_comment_confirmation", @"dislike_comment_confirmation",
            @"follow_confirmation", @"open_in_safari", @"upload_hd", @"extended_bio",
            @"extendedComment", @"app_lock", @"fake_changes", @"fake_verified",
            @"flex_en", @"en_region", @"show_region_change", @"en_livefunc",
            @"playback_en", @"ghost_read_receipts", @"ghost_typing", @"sanitize_links",
            @"disable_screenshot_detection", @"disable_telemetry", @"developer_mode",
            @"following_count", @"follower_count", @"region", @"live_action",
            @"playback_speed", @"offline_videos_limit", @"ab_overrides",
            @"tweakiktok_language", @"tweakiktok_language_manually_set"
        ];
        [s_registeredSettingKeys addObjectsFromArray:defaultKeys];
    });
    @synchronized (s_registeredSettingKeys) {
        return [s_registeredSettingKeys copy];
    }
}

+ (NSDictionary *)exportSettingsPayload {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSMutableDictionary *settingsDict = [NSMutableDictionary dictionary];
    
    NSSet<NSString *> *allKeys = [self allSettingKeys];
    for (NSString *key in allKeys) {
        id val = [defaults objectForKey:key];
        if (val != nil) {
            settingsDict[key] = val;
        } else if ([self isKnownBoolKey:key]) {
            // Varsayılan açık/kapalı durumunu yansıt
            settingsDict[key] = @([self defaultBoolValueForKey:key]);
        }
    }
    
    NSArray *extraKeys = @[
        @"tweakiktok_language", @"tweakiktok_language_manually_set",
        @"following_count", @"follower_count", @"playback_speed",
        @"live_action", @"offline_videos_limit", @"region", @"ab_overrides"
    ];
    for (NSString *k in extraKeys) {
        id v = [defaults objectForKey:k];
        if (v != nil && settingsDict[k] == nil) {
            settingsDict[k] = v;
        }
    }
    
    NSDateFormatter *dateFormatter = [[NSDateFormatter alloc] init];
    [dateFormatter setLocale:[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]];
    [dateFormatter setDateFormat:@"yyyy-MM-dd HH:mm:ss"];
    NSString *exportDate = [dateFormatter stringFromDate:[NSDate date]];
    
    return @{
        @"tweak": @"TweakiTok",
        @"version": @"47.7.0",
        @"export_date": exportDate ?: @"",
        @"settings": settingsDict
    };
}

+ (NSUInteger)importSettingsFromDictionary:(NSDictionary *)jsonDict {
    if (![jsonDict isKindOfClass:[NSDictionary class]]) {
        return 0;
    }
    
    NSDictionary *settings = jsonDict[@"settings"];
    if (![settings isKindOfClass:[NSDictionary class]]) {
        settings = jsonDict;
    }
    
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSUInteger importedCount = 0;
    
    NSSet *ignoredKeys = [NSSet setWithObjects:@"tweak", @"version", @"export_date", @"settings", @"bundle_id", nil];
    
    for (NSString *key in settings) {
        if (![key isKindOfClass:[NSString class]] || [ignoredKeys containsObject:key]) {
            continue;
        }
        
        id value = settings[key];
        if (value == nil || [value isKindOfClass:[NSNull class]]) {
            [defaults removeObjectForKey:key];
        } else {
            [defaults setObject:value forKey:key];
        }
        importedCount++;
    }
    
    [defaults synchronize];
    [self syncWithTikTokLanguageIfNeeded];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"TweakiTokRefreshRateDidChangeNotification" object:nil];
    
    return importedCount;
}

@end