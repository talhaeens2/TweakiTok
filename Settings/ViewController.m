//
//  ViewController.m
//  StaticTableView
//
//  Created by raul on 08/10/2024.
//

#import "ViewController.h"
#if __has_include(<UniformTypeIdentifiers/UniformTypeIdentifiers.h>)
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#endif
#import <MobileCoreServices/MobileCoreServices.h>
#import "CountryTable.h"
#import "LiveActions.h"
#import "PlaybackSpeed.h"
#import "OfflineVideosLimit.h"
#import "LabsViewController.h"
#import "../BHIManager.h"

@interface ViewController ()
@property (nonatomic, strong) UITableView *staticTable;
@property (nonatomic, assign) BOOL isAdditionalCellVisible;
@property (nonatomic, assign) UIImage *devImage;
@property (nonatomic, assign) BOOL isExportingSettings;
@property (nonatomic, copy) NSString *cacheSizeText;
@end

@implementation ViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor systemBackgroundColor];
    
    self.title = [BHIManager isTurkish] ? @"TweakiTok Ayarları" : @"TweakiTok Settings";
    
    if (@available(iOS 13.0, *)) {
        UINavigationBarAppearance *appearance = [[UINavigationBarAppearance alloc] init];
        [appearance configureWithDefaultBackground];
        appearance.backgroundColor = [UIColor systemBackgroundColor];
        appearance.titleTextAttributes = @{
            NSForegroundColorAttributeName: [UIColor labelColor]
        };
        self.navigationController.navigationBar.standardAppearance = appearance;
        self.navigationController.navigationBar.scrollEdgeAppearance = appearance;
        self.navigationController.navigationBar.compactAppearance = appearance;
    }
    
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:[BHIManager isTurkish] ? @"Kapat" : @"Done" style:UIBarButtonItemStyleDone target:self action:@selector(dismissSettings)];
    
    self.staticTable = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.staticTable.translatesAutoresizingMaskIntoConstraints = NO;
    self.staticTable.backgroundColor = [UIColor systemBackgroundColor];
    [self.view addSubview:self.staticTable];
    [NSLayoutConstraint activateConstraints:@[
        [self.staticTable.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.staticTable.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.staticTable.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.staticTable.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];
    self.staticTable.dataSource = self;
    self.staticTable.delegate = self;
    self.staticTable.tableFooterView = [[UIView alloc] initWithFrame:CGRectZero];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(regionSelected:)
                                                 name:@"RegionSelectedNotification"
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(onTweakiTokLanguageChanged:)
                                                 name:@"TweakiTokLanguageDidChangeNotification"
                                               object:nil];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)onTweakiTokLanguageChanged:(NSNotification *)note {
    dispatch_async(dispatch_get_main_queue(), ^{
        BOOL tr = [BHIManager isTurkish];
        self.title = tr ? @"TweakiTok Ayarları" : @"TweakiTok Settings";
        self.navigationItem.rightBarButtonItem.title = tr ? @"Kapat" : @"Close";
        [self.staticTable reloadData];
    });
}

- (void)dismissSettings {
    [self dismissViewControllerAnimated:YES completion:^{
        [[NSNotificationCenter defaultCenter] postNotificationName:@"TweakiTokSettingsDidDismissNotification" object:nil];
    }];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [BHIManager syncWithTikTokLanguageIfNeeded];
    BOOL tr = [BHIManager isTurkish];
    self.title = tr ? @"TweakiTok Ayarları" : @"TweakiTok Settings";
    self.navigationItem.rightBarButtonItem.title = tr ? @"Kapat" : @"Close";
    [self.staticTable reloadData];
    [self refreshCacheSize];
    if (@available(iOS 13.0, *)) {
        UINavigationBarAppearance *appearance = [[UINavigationBarAppearance alloc] init];
        [appearance configureWithDefaultBackground];
        appearance.backgroundColor = [UIColor systemBackgroundColor];
        appearance.titleTextAttributes = @{
            NSForegroundColorAttributeName: [UIColor labelColor]
        };
        self.navigationController.navigationBar.standardAppearance = appearance;
        self.navigationController.navigationBar.scrollEdgeAppearance = appearance;
        self.navigationController.navigationBar.compactAppearance = appearance;
    }
}

- (void)regionSelected:(NSNotification *)notification {
    [self.staticTable reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 14;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    BOOL tr = [BHIManager isTurkish];
    switch (section) {
        case 0:
            return tr ? @"Akış (Feed)" : @"Feed";
        case 1:
            return tr ? @"Profil" : @"Profile";
        case 2:
            return tr ? @"Onay Pencereleri" : @"Confirm";
        case 3:
            return tr ? @"Diğer" : @"Other";
        case 4:
            return tr ? @"Bölge (Region)" : @"Region";
        case 5:
            return tr ? @"Canlı Yayın Butonu İşlevi" : @"Live Button Function";
        case 6:
            return tr ? @"Oynatma Hızı" : @"Playback Speed";
        case 7:
            return tr ? @"Geliştirici" : @"Developer";
        case 8:
            return tr ? @"Gizlilik" : @"Privacy";
        case 9:
            return tr ? @"Çevrimdışı Videolar" : @"Offline Videos";
        case 10:
            return tr ? @"Deneysel (Labs)" : @"Labs";
        case 11:
            return tr ? @"Dil (Language)" : @"Language (Dil)";
        case 12:
            return tr ? @"Yedekleme ve Geri Yükleme" : @"Backup & Restore";
        case 13:
            return tr ? @"Geliştirici & Sıfırla" : @"Developer & Reset";
        default:
            break;
    }
    return @"";
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    switch (section) {
        case 0: return 23;
        case 1: return 5;
        case 2: return 4;
        case 3: return 10;
        case 4: return 4;
        case 5: return 2;
        case 6: return 2;
        case 7: return 1;
        case 8: return 5;
        case 9: return 1;
        case 10: return 1;
        case 11: return 1;
        case 12: return 2;
        case 13: return 3;
        default: return 0;
    }
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    BOOL tr = [BHIManager isTurkish];
    if (indexPath.section == 0) {
        switch (indexPath.row) {
            case 0:
                return [self createSwitchCellWithTitle:tr ? @"Reklamları Gizle" : @"Hide Ads"
                                                Detail:tr ? @"Uygulamadaki tüm reklamları gizler" : @"Hide all ads from the app"
                                                   Key:@"hide_ads"];
            case 1:
                return [self createSwitchCellWithTitle:tr ? @"TweakiTok Menü Butonu" : @"TweakiTok Menu Button"
                                                Detail:tr ? @"Sağ tarafa (profil resminin üstüne) indirme ve ekranı temizleme butonunu ekler" : @"Add download and clear screen menu button on the right side (above avatar)"
                                                   Key:@"download_button"];
            case 2:
                return [self createSwitchCellWithTitle:tr ? @"Paylaşım Menüsü" : @"Share Sheet"
                                                Detail:tr ? @"İndirilenleri doğrudan iOS paylaşım ekranında açar" : @"Enable sharing options in share sheet"
                                                   Key:@"share_sheet"];
            case 3:
                return [self createSwitchCellWithTitle:tr ? @"Filigranı Kaldır" : @"Remove Watermark"
                                                Detail:tr ? @"Videolardaki TikTok filigranını kaldırır" : @"Remove the TikTok watermark from videos"
                                                   Key:@"remove_watermark"];
            case 4:
                return [self createSwitchCellWithTitle:tr ? @"Ekranı Temizleme Butonu" : @"Clear Screen Button"
                                                Detail:tr ? @"TweakiTok menüsüne ekranı temizleme seçeneğini ekler" : @"Enable clear screen option in TweakiTok menu"
                                                   Key:@"remove_elements_button"];
            case 5:
                return [self createSwitchCellWithTitle:tr ? @"Döngüyü Durdur" : @"Stop Playback"
                                                Detail:tr ? @"Video bittiğinde otomatik duraklatır" : @"Stop video playback automatically"
                                                   Key:@"stop_play"];
            case 6:
                return [self createSwitchCellWithTitle:tr ? @"İlerleme Çubuğunu Göster" : @"Show Progress Bar"
                                                Detail:tr ? @"Video oynatılırken sarma çubuğunu zorla gösterir" : @"Display progress bar on video playback"
                                                   Key:@"show_porgress_bar"];
            case 7:
                return [self createSwitchCellWithTitle:tr ? @"Şeffaf Yorumlar" : @"Transparent Comments"
                                                Detail:tr ? @"Yorum panelinin arka planını yarı saydam yapar" : @"Make comments transparent"
                                                   Key:@"transparent_commnet"];
            case 8:
                return [self createSwitchCellWithTitle:tr ? @"Kullanıcı Adlarını Göster" : @"Show Usernames"
                                                Detail:tr ? @"Görünen ad yerine @kullanıcıadı gösterir" : @"Display usernames on videos"
                                                   Key:@"show_username"];
            case 9:
                return [self createSwitchCellWithTitle:tr ? @"Hassas İçerik Filtresini Kapat" : @"Disable Sensitive Content"
                                                Detail:tr ? @"Hassas içerik sansürünü ve uyarısını kaldırır" : @"Disable sensitive content filter"
                                                   Key:@"disable_unsensitive"];
            case 10:
                return [self createSwitchCellWithTitle:tr ? @"Uyarıları Kapat" : @"Disable Warnings"
                                                Detail:tr ? @"COVID, güvenlik vb. uyarı kartlarını gizler" : @"Disable TikTok warnings"
                                                   Key:@"disable_warnings"];
            case 11:
                return [self createSwitchCellWithTitle:tr ? @"Canlı Yayınları Gizle" : @"Disable Live Streaming"
                                                Detail:tr ? @"Akışta çıkan canlı yayınları devre dışı bırakır" : @"Disable live video streaming"
                                                   Key:@"disable_live"];
            case 12:
                return [self createSwitchCellWithTitle:tr ? @"Önerileri Atla" : @"Skip Recommendations"
                                                Detail:tr ? @"TikTok'un önerdiği videoları otomatik atlar" : @"Skip recommended videos"
                                                   Key:@"skip_recommnedations"];
            case 13:
                return [self createSwitchCellWithTitle:tr ? @"Yükleme Bölgesi Bayrağı" : @"Upload Region"
                                                Detail:tr ? @"Kullanıcı adının yanına yüklendiği ülkenin bayrağını ekler" : @"Show Upload Region Flag Next to Username"
                                                   Key:@"upload_region"];
            case 14:
                return [self createSwitchCellWithTitle:tr ? @"Hikaye İndirme Butonu" : @"Story Download Button"
                                                Detail:tr ? @"Hikaye paylaşım menüsüne (Bildir butonunun yanına) İndir butonunu ekler" : @"Add download button to the story share menu (next to Report)"
                                                   Key:@"download_story"];
            case 15:
                return [self createSwitchCellWithTitle:tr ? @"Canlı Yayın Kaydet Butonu" : @"Live Record Button"
                                                Detail:tr ? @"Canlı yayınlarda sağ üst kısma ekran kaydetme butonunu ekler" : @"Add screen record button to the top right in live streams"
                                                   Key:@"live_record_button"];
            case 16:
                return [self createSwitchCellWithTitle:tr ? @"Kapak Resmini İndir" : @"Download Cover Image"
                                                Detail:tr ? @"İndirme menüsüne videonun kapak resmini kaydetme seçeneğini ekler" : @"Add option to save video cover image in download menu"
                                                   Key:@"download_cover_image"];
            case 17:
                return [self createSwitchCellWithTitle:tr ? @"Paylaşım Tarihini Her Zaman Göster" : @"Always Show Publish Date"
                                                Detail:tr ? @"Videonun ne zaman paylaşıldığını içerik üreticisinin adının yanında tam tarih/saat olarak gösterir ve profil videolarını sıralar." : @"Shows the exact publish date and time next to the creator's name on all feeds and orders profile videos."
                                                   Key:@"always_show_publish_date"];
            case 18:
                return [self createSwitchCellWithTitle:tr ? @"Yorumu Kullanıcı Adı Olmadan Kopyala" : @"Copy Comment Without Username"
                                                Detail:tr ? @"Yorum kopyalandığında başındaki @kullanıcıadı etiketini kaldırarak yalnızca yorum metnini kopyalar" : @"Copies only the comment text without the @username prefix when copying a comment"
                                                   Key:@"copy_comment_without_username"];
            case 19:
                return [self createSwitchCellWithTitle:tr ? @"Kaldığı Yerden Devam Et" : @"Resume Videos After Scrolling"
                                                Detail:tr ? @"Bir videodan ayrılıp geri dönüldüğünde videoyu baştan başlatmak yerine en son kalınan süreden devam ettirir" : @"Resume playback from the previous position when returning to a video"
                                                   Key:@"resume_video_playback"];
            case 20:
                return [self createSwitchCellWithTitle:tr ? @"Ekran Yenileme Hızını Koru (120 Hz)" : @"Keep Screen Refresh Rate (120 Hz)"
                                                Detail:tr ? @"Cihazın desteklediği maksimum yenileme hızını (120 Hz) sürekli aktif tutar, video ve hikayelerde hız düşmesini engeller. Şarjınız daha hızlı tükenir." : @"Keeps the screen refresh rate locked at the device maximum (120 Hz), preventing drops in videos and stories. Drains battery faster."
                                                   Key:@"keep_refresh_rate"];
            case 21:
                return [self createSwitchCellWithTitle:tr ? @"Yorumları Otomatik Çevir" : @"Auto Translate Comments"
                                                Detail:tr ? @"Yorumlar açıldığı anda TikTok dil ayarlarınıza göre otomatik olarak çevrilir" : @"Automatically translate comments on load into your preferred language"
                                                   Key:@"auto_translate_comments"];
            case 22:
                return [self createSwitchCellWithTitle:tr ? @"Yorum Çıkartmalarını İndir" : @"Download Comment Stickers"
                                                Detail:tr ? @"Yorumlardaki çıkartmalara basılı tutarak veya yorum menüsünden galeriye fotoğraf olarak indirmeyi sağlar" : @"Allows downloading comment stickers to the Photos app via long press or the comment menu"
                                                   Key:@"download_comment_stickers"];
            default:
                break;
        }
    } else if (indexPath.section == 1) {
        switch (indexPath.row) {
            case 0:
                return [self createSwitchCellWithTitle:tr ? @"Profil Resmini Kaydet" : @"Profile Save"
                                                Detail:tr ? @"Profil resmine uzun basarak galeriye kaydeder" : @"Save profile details to clipboard"
                                                   Key:@"save_profile"];
            case 1:
                return [self createSwitchCellWithTitle:tr ? @"Profil Bilgilerini Kopyala" : @"Profile Copy"
                                                Detail:tr ? @"Profile uzun basarak bilgileri panoya kopyalar" : @"Copy profile information"
                                                   Key:@"copy_profile_information"];
            case 2:
                return [self createSwitchCellWithTitle:tr ? @"Video Beğeni Sayısı" : @"Video Like Count"
                                                Detail:tr ? @"Profil ızgarasında video beğeni sayılarını gösterir" : @"Show the number of likes on videos"
                                                   Key:@"video_like_count"];
            case 3:
                return [self createSwitchCellWithTitle:tr ? @"Video Yüklenme Tarihi" : @"Video Upload Date"
                                                Detail:tr ? @"Profil ızgarasında videonun yüklenme tarihini gösterir" : @"Show the date videos were uploaded"
                                                   Key:@"video_upload_date"];
            case 4:
                return [self createSwitchCellWithTitle:tr ? @"Takip Durumu Göstergesi" : @"Follow Status Indicator"
                                                Detail:tr ? @"Kullanıcı adının yanında sizi takip edip etmediğini gösterir" : @"Show whether user follows you next to their username"
                                                   Key:@"follow_status_badge"];
            default:
                break;
        }
    } else if (indexPath.section == 2) {
        switch (indexPath.row) {
            case 0:
                return [self createSwitchCellWithTitle:tr ? @"Beğeni Onayı" : @"Like Confirmation"
                                                Detail:tr ? @"Videoyu beğenmeden önce onay ister" : @"Confirm before liking a video"
                                                   Key:@"like_confirm"];
            case 1:
                return [self createSwitchCellWithTitle:tr ? @"Yorum Beğeni Onayı" : @"Like Comment Confirmation"
                                                Detail:tr ? @"Yorumu beğenmeden önce onay ister" : @"Confirm before liking a comment"
                                                   Key:@"like_comment_confirm"];
            case 2:
                return [self createSwitchCellWithTitle:tr ? @"Yorum Beğenmeme Onayı" : @"Dislike Comment Confirmation"
                                                Detail:tr ? @"Yorumu beğenmemeden önce onay ister" : @"Confirm before disliking a comment"
                                                   Key:@"dislike_comment_confirm"];
            case 3:
                return [self createSwitchCellWithTitle:tr ? @"Takip Onayı" : @"Follow Confirmation"
                                                Detail:tr ? @"Birini takip etmeden önce onay ister" : @"Confirm before following a user"
                                                   Key:@"follow_confirm"];
            default:
                break;
        }
    } else if (indexPath.section == 3) {
        switch (indexPath.row) {
            case 0:
                return [self createSwitchCellWithTitle:tr ? @"Daima Safari'de Aç" : @"Always Open Safari"
                                                Detail:tr ? @"Bağlantıları doğrudan sistem Safari tarayıcısında açar" : @"Always open links in Safari"
                                                   Key:@"openInBrowser"];
            case 1:
                return [self createSwitchCellWithTitle:tr ? @"Sahte Verileri Aç" : @"Enable Fake Changes"
                                                Detail:tr ? @"Özel sahte profil verilerini etkinleştirir" : @"Enable fake profile changes"
                                                   Key:@"en_fake"];
            case 2: {
                UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
                
                UILabel *followerLabel = [[UILabel alloc] init];
                followerLabel.text = tr ? @"Takipçi:" : @"Follower:";
                followerLabel.font = [UIFont systemFontOfSize:16];
                followerLabel.translatesAutoresizingMaskIntoConstraints = NO;
                [cell.contentView addSubview:followerLabel];
                
                UITextField *textField = [[UITextField alloc] init];
                textField.placeholder = tr ? @"Takipçi sayısı girin" : @"Enter follower count";
                textField.borderStyle = UITextBorderStyleRoundedRect;
                textField.delegate = self;
                textField.tag = 2;
                textField.returnKeyType = UIReturnKeyDone;
                textField.translatesAutoresizingMaskIntoConstraints = NO;
                [cell.contentView addSubview:textField];
                
                [NSLayoutConstraint activateConstraints:@[
                    [followerLabel.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:15],
                    [followerLabel.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
                    [followerLabel.widthAnchor constraintEqualToConstant:100],
                    
                    [textField.leadingAnchor constraintEqualToAnchor:followerLabel.trailingAnchor constant:10],
                    [textField.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-15],
                    [textField.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
                    [textField.heightAnchor constraintEqualToConstant:30]
                ]];
                NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
                NSString *savedText = [defaults stringForKey:@"follower_count"];
                if (savedText) {
                    textField.text = savedText;
                }
                
                return cell;
            }
            case 3: {
                UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
                
                UILabel *followingLabel = [[UILabel alloc] init];
                followingLabel.text = tr ? @"Takip Edilen:" : @"Following:";
                followingLabel.font = [UIFont systemFontOfSize:16];
                followingLabel.translatesAutoresizingMaskIntoConstraints = NO;
                [cell.contentView addSubview:followingLabel];
                
                UITextField *textField = [[UITextField alloc] init];
                textField.placeholder = tr ? @"Takip edilen sayısı girin" : @"Enter following count";
                textField.borderStyle = UITextBorderStyleRoundedRect;
                textField.delegate = self;
                textField.tag = 1;
                textField.returnKeyType = UIReturnKeyDone;
                textField.translatesAutoresizingMaskIntoConstraints = NO;
                [cell.contentView addSubview:textField];
                
                [NSLayoutConstraint activateConstraints:@[
                    [followingLabel.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:15],
                    [followingLabel.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
                    [followingLabel.widthAnchor constraintEqualToConstant:100],
                    
                    [textField.leadingAnchor constraintEqualToAnchor:followingLabel.trailingAnchor constant:10],
                    [textField.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-15],
                    [textField.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
                    [textField.heightAnchor constraintEqualToConstant:30]
                ]];
                
                NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
                NSString *savedText = [defaults stringForKey:@"following_count"];
                if (savedText) {
                    textField.text = savedText;
                }
                
                return cell;
            }
            case 4:
                return [self createSwitchCellWithTitle:tr ? @"Sahte Mavi Tik" : @"Fake Verified"
                                                Detail:tr ? @"Profilinizde doğrulanmış onay rozeti gösterir" : @"Make your account appear verified"
                                                   Key:@"fake_verify"];
            case 5:
                return [self createSwitchCellWithTitle:tr ? @"Genişletilmiş Biyo" : @"Extended Bio"
                                                Detail:tr ? @"Profil biyografisindeki karakter sınırını kaldırır" : @"Extend bio section of your profile"
                                                   Key:@"extended_bio"];
            case 6:
                return [self createSwitchCellWithTitle:tr ? @"Genişletilmiş Yorumlar" : @"Extended Comments"
                                                Detail:tr ? @"Yorum yazma alanındaki karakter sınırını kaldırır" : @"Extend the length of your comments"
                                                   Key:@"extendedComment"];
            case 7:
                return [self createSwitchCellWithTitle:tr ? @"HD Video Yükleme" : @"Upload HD"
                                                Detail:tr ? @"Videoları doğrudan HD kalitede yükler" : @"Upload videos in HD quality"
                                                   Key:@"upload_hd"];
            case 8:
                return [self createSwitchCellWithTitle:tr ? @"Uygulama Kilidi" : @"App Lock"
                                                Detail:tr ? @"Uygulamayı Face ID / Parola ile kilitler" : @"Lock the app with a passcode"
                                                   Key:@"padlock"];
            case 9:
                return [self createSwitchCellWithTitle:tr ? @"FLEX'i Etkinleştir" : @"Enable Flex"
                                                Detail:tr ? @"Geliştirici konsolunu açar (Sadece geliştiriciler için)" : @"Developers Only, DON'T touch it if you don't know what you are doing."
                                                   Key:@"flex_enebaled"];
            default:
                break;
        }
    } else if (indexPath.section == 4) {
        switch (indexPath.row) {
            case 0:
                return [self createSwitchCellWithTitle:tr ? @"Bölge Değiştirmeyi Aç" : @"Enable Region Changing"
                                                Detail:tr ? @"Özel bölge/konum değiştirme işlevini aktif eder" : @"Enable region changing functionality"
                                                   Key:@"en_region"];
            case 1: {
                NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
                UITableViewCell *regions = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
                regions.textLabel.text = tr ? @"Bölgeler" : @"Regions";
                NSDictionary *selectedRegion = [defaults dictionaryForKey:@"region"];
                if (selectedRegion) {
                    NSString *areaName = tr ? (selectedRegion[@"area_tr"] ?: selectedRegion[@"area"]) : selectedRegion[@"area"];
                    regions.detailTextLabel.text = areaName ?: (tr ? @"Seçilmedi" : @"None");
                } else {
                    regions.detailTextLabel.text = tr ? @"Seçilmedi" : @"None";
                }
                return regions;
            }
            case 2:
                return [self createSwitchCellWithTitle:tr ? @"Bölge Değiştirme Girişini Göster" : @"Show Region Change Option"
                                                Detail:tr ? @"TikTok resmi hesap bölgesi değiştirme girişini ayarlarda gösterir" : @"Surface TikTok's official account region change entry in settings"
                                                   Key:@"show_region_change_option"];
            case 3: {
                UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
                cell.textLabel.text = tr ? @"Bölgeyi Değiştir (Resmi)" : @"Change Region (Official)";
                cell.textLabel.textColor = [UIColor systemBlueColor];
                cell.detailTextLabel.text = tr ? @"TikTok resmi bölge değiştirme sayfasını açar" : @"Open TikTok official region change page directly";
                cell.imageView.image = [UIImage systemImageNamed:@"arrow.up.right.square"];
                cell.detailTextLabel.textColor = [UIColor systemGrayColor];
                return cell;
            }
            default:
                break;
        }
    } else if (indexPath.section == 5) {
        switch (indexPath.row) {
            case 0:
                return [self createSwitchCellWithTitle:tr ? @"Canlı Buton Eylemi" : @"Live Button Action"
                                                Detail:tr ? @"Sol üstteki butonun varsayılan işlevini değiştirir" : @"Change The Default Live Button Action"
                                                   Key:@"en_livefunc"];
            case 1: {
                NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
                UITableViewCell *liveAction = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
                liveAction.textLabel.text = tr ? @"Eylemler" : @"Actions";
                NSString *selectedLiveAction = [defaults valueForKey:@"live_action"];
                NSArray *liveFuncTitles = tr ? @[@"Varsayılan", @"TweakiTok Ayarları", @"Oynatma Hızı"] : @[@"Default", @"TweakiTok Settings", @"Playback Speed"];
                if (selectedLiveAction != nil) {
                    liveAction.detailTextLabel.text = [NSString stringWithFormat:@"%@", [liveFuncTitles objectAtIndex:[selectedLiveAction integerValue]]];
                }
                
                return liveAction;
            }
            default:
                break;
        }
    } else if (indexPath.section == 6) {
        switch (indexPath.row) {
            case 0: {
                return [self createSwitchCellWithTitle:tr ? @"Kalıcı Oynatma Hızı" : @"Playback Speed"
                                                Detail:tr ? @"Sabit video oynatma hızını aktif eder" : @"Enable Presistent Playback Speed."
                                                   Key:@"playback_en"];
            }
            case 1: {
                UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
                cell.textLabel.text = tr ? @"Hızlar" : @"Speeds";
                
                NSNumber *selectedSpeed = [BHIManager selectedSpeed];
                cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ x", selectedSpeed];
                return cell;
            }
        }
    }
    else if (indexPath.section == 7) {
        switch (indexPath.row) {
            case 0: {
                UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
                cell.textLabel.text = @"TweakiTok";
                cell.textLabel.textColor = [UIColor systemBlueColor];
                cell.detailTextLabel.text = tr ? @"Açık Kaynak Kod & Güncellemeler (talhaeenss)" : @"Source Code & Updates (talhaeenss)";
                cell.imageView.image = [UIImage systemImageNamed:@"link"];
                cell.detailTextLabel.textColor = [UIColor systemGrayColor];
                return cell;
            }
            default:
                break;
        }
    }
    else if (indexPath.section == 8) {
        switch (indexPath.row) {
            case 0:
                return [self createSwitchCellWithTitle:tr ? @"Hayalet Modu: Okundu Bilgisi" : @"Ghost Mode: Read Receipts"
                                                Detail:tr ? @"DM mesajlarını görüldü bildirimi gitmeden okur" : @"Read DMs without sending seen receipts"
                                                   Key:@"ghost_read_receipts"];
            case 1:
                return [self createSwitchCellWithTitle:tr ? @"Hayalet Modu: Yazıyor Bilgisi" : @"Ghost Mode: Typing"
                                                Detail:tr ? @"DM'lerde yazarken yazıyor bildirimini engeller" : @"Type without sending typing indicators"
                                                   Key:@"ghost_typing"];
            case 2:
                return [self createSwitchCellWithTitle:tr ? @"Paylaşım Bağlantılarını Temizle" : @"Sanitize sharing links"
                                                Detail:tr ? @"Gizliliğinizi korumak için paylaşılan TikTok bağlantılarındaki izleme parametrelerini kaldırır." : @"Removes tracking parameters from shared TikTok links to protect your privacy."
                                                   Key:@"sanitize_links"];
            case 3:
                return [self createSwitchCellWithTitle:tr ? @"Ekran Yakalama Algılamasını Kapat" : @"Disable screen capture detection"
                                                Detail:tr ? @"TikTok'un ekran görüntüsü ve ekran kaydı alındığını algılamasını engeller." : @"Prevents TikTok from detecting screenshots and screen recordings."
                                                   Key:@"disable_screenshot_detection"];
            case 4:
                return [self createSwitchCellWithTitle:tr ? @"Telemetriyi Devre Dışı Bırak" : @"Disable telemetry"
                                                Detail:tr ? @"ByteDance sunucularına gönderilen analitik ve tanılama verilerini engeller." : @"Blocks analytics and tracking data sent to ByteDance servers."
                                                   Key:@"disable_telemetry"];
            default:
                break;
        }
    }
    else if (indexPath.section == 9) {
        switch (indexPath.row) {
            case 0: {
                NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
                UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
                cell.textLabel.text = tr ? @"Video Limiti" : @"Videos Limit";
                NSNumber *limit = [defaults objectForKey:@"offline_videos_limit"];
                if (limit != nil && [limit integerValue] > 0) {
                    cell.detailTextLabel.text = tr ? [NSString stringWithFormat:@"%@ video", limit] : [NSString stringWithFormat:@"%@ videos", limit];
                } else {
                    cell.detailTextLabel.text = tr ? @"Varsayılan" : @"Default";
                }
                return cell;
            }
            default:
                break;
        }
    }
    else if (indexPath.section == 10) {
        switch (indexPath.row) {
            case 0: {
                UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
                cell.textLabel.text = tr ? @"A/B Deney Gezgini" : @"A/B Experiment Explorer";
                cell.textLabel.textColor = [UIColor systemBlueColor];
                cell.detailTextLabel.text = tr ? @"TikTok dahili A/B bayraklarını görüntüleyin ve değiştirin" : @"View & override TikTok's internal A/B flags";
                cell.imageView.image = [UIImage systemImageNamed:@"flask"];
                cell.detailTextLabel.textColor = [UIColor systemGrayColor];
                return cell;
            }
            default:
                break;
        }
    }
    else if (indexPath.section == 11) {
        switch (indexPath.row) {
            case 0: {
                UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
                cell.textLabel.text = @"Language / Dil";
                cell.detailTextLabel.text = tr ? @"Arayüz dili: Türkçe (Değiştirmek için dokunun)" : @"Interface language: English (Tap to change)";
                cell.detailTextLabel.textColor = [UIColor systemGrayColor];
                
                UISegmentedControl *langSeg = [[UISegmentedControl alloc] initWithItems:@[@"English", @"Türkçe"]];
                langSeg.selectedSegmentIndex = tr ? 1 : 0;
                [langSeg addTarget:self action:@selector(languageSegmentChanged:) forControlEvents:UIControlEventValueChanged];
                cell.accessoryView = langSeg;
                return cell;
            }
            default:
                break;
        }
    }
    else if (indexPath.section == 12) {
        UIColor *grayBgColor = [UIColor colorWithDynamicProvider:^UIColor * _Nonnull(UITraitCollection * _Nonnull tc) {
            if (tc.userInterfaceStyle == UIUserInterfaceStyleDark) {
                return [UIColor colorWithWhite:0.35 alpha:1.0];
            } else {
                return [UIColor colorWithWhite:0.86 alpha:1.0];
            }
        }];
        UIColor *btnTitleColor = [UIColor labelColor];
        
        UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        
        UILabel *titleLabel = [[UILabel alloc] init];
        titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
        titleLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightRegular];
        titleLabel.textColor = [UIColor labelColor];
        [cell.contentView addSubview:titleLabel];
        
        UILabel *detailLabel = [[UILabel alloc] init];
        detailLabel.translatesAutoresizingMaskIntoConstraints = NO;
        detailLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
        detailLabel.textColor = [UIColor systemGrayColor];
        detailLabel.numberOfLines = 0;
        [cell.contentView addSubview:detailLabel];
        
        UIButton *actionBtn = [UIButton buttonWithType:UIButtonTypeSystem];
        actionBtn.translatesAutoresizingMaskIntoConstraints = NO;
        [actionBtn setTitleColor:btnTitleColor forState:UIControlStateNormal];
        actionBtn.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
        actionBtn.backgroundColor = grayBgColor;
        actionBtn.layer.cornerRadius = 14;
        actionBtn.layer.masksToBounds = YES;
        actionBtn.contentEdgeInsets = UIEdgeInsetsMake(6, 14, 6, 14);
        [cell.contentView addSubview:actionBtn];
        
        [NSLayoutConstraint activateConstraints:@[
            [actionBtn.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-16],
            [actionBtn.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
            
            [titleLabel.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:16],
            [titleLabel.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:11],
            [titleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:actionBtn.leadingAnchor constant:-12],
            
            [detailLabel.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:16],
            [detailLabel.topAnchor constraintEqualToAnchor:titleLabel.bottomAnchor constant:3],
            [detailLabel.trailingAnchor constraintLessThanOrEqualToAnchor:actionBtn.leadingAnchor constant:-12],
            [detailLabel.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-11],
        ]];
        
        if (indexPath.row == 0) {
            titleLabel.text = tr ? @"Ayarları Dışa Aktar" : @"Export Settings";
            detailLabel.text = tr ? @"Mevcut tüm ayarları .json dosyası olarak kaydeder" : @"Export all current settings to a .json file";
            [actionBtn setTitle:tr ? @"Dışa Aktar" : @"Export" forState:UIControlStateNormal];
            [actionBtn addTarget:self action:@selector(exportSettingsButtonTapped:) forControlEvents:UIControlEventTouchUpInside];
            cell.separatorInset = UIEdgeInsetsMake(0, 10000, 0, 0);
        } else {
            titleLabel.text = tr ? @"Ayarları İçe Aktar" : @"Import Settings";
            detailLabel.text = tr ? @"Yedeklenmiş .json dosyasından ayarları yükler" : @"Restore settings from a .json file";
            [actionBtn setTitle:tr ? @"İçe Aktar" : @"Import" forState:UIControlStateNormal];
            [actionBtn addTarget:self action:@selector(importSettingsButtonTapped:) forControlEvents:UIControlEventTouchUpInside];
            cell.separatorInset = UIEdgeInsetsMake(0, 16, 0, 0);
        }
        
        return cell;
    }
    else if (indexPath.section == 13) {
        switch (indexPath.row) {
            case 0: {
                UITableViewCell *cell = [self createSwitchCellWithTitle:tr ? @"Geliştirici Modu" : @"Developer Mode"
                                                                Detail:tr ? @"Ayrıntılı sistem ve hata ayıklama bildirimlerini aktifleştirir" : @"Enables verbose diagnostics and debug logging"
                                                                   Key:@"developer_mode"];
                return cell;
            }
            case 1: {
                UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
                cell.imageView.image = [UIImage systemImageNamed:@"trash"];
                cell.imageView.tintColor = [UIColor systemRedColor];
                cell.textLabel.text = tr ? @"Önbelleği Temizle" : @"Clear Cache";
                cell.textLabel.textColor = [UIColor systemRedColor];
                cell.detailTextLabel.text = self.cacheSizeText ?: (tr ? @"Hesaplanıyor..." : @"Calculating...");
                cell.detailTextLabel.textColor = [UIColor systemGrayColor];
                cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
                cell.selectionStyle = UITableViewCellSelectionStyleDefault;
                return cell;
            }
            case 2: {
                UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
                cell.textLabel.text = tr ? @"Ayarları Sıfırla" : @"Reset Settings";
                cell.detailTextLabel.text = tr ? @"Tüm ayarları ilk yükleme varsayılanlarına döndürür" : @"Reset all settings back to factory defaults";
                cell.detailTextLabel.textColor = [UIColor systemGrayColor];
                cell.detailTextLabel.numberOfLines = 0;
                
                UIButton *resetBtn = [UIButton buttonWithType:UIButtonTypeSystem];
                [resetBtn setTitle:tr ? @"Sıfırla" : @"Reset" forState:UIControlStateNormal];
                [resetBtn setTitleColor:[UIColor systemRedColor] forState:UIControlStateNormal];
                resetBtn.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
                resetBtn.backgroundColor = [[UIColor systemRedColor] colorWithAlphaComponent:0.12];
                resetBtn.layer.cornerRadius = 14;
                resetBtn.layer.masksToBounds = YES;
                resetBtn.contentEdgeInsets = UIEdgeInsetsMake(6, 14, 6, 14);
                [resetBtn sizeToFit];
                [resetBtn addTarget:self action:@selector(resetSettingsButtonTapped:) forControlEvents:UIControlEventTouchUpInside];
                cell.accessoryView = resetBtn;
                cell.selectionStyle = UITableViewCellSelectionStyleNone;
                return cell;
            }
            default:
                break;
        }
    }
    return [UITableViewCell new];
}

- (void)presentModalNavWithRoot:(UIViewController *)rootVC {
    UINavigationController *navController = [[UINavigationController alloc] initWithRootViewController:rootVC];
    if (@available(iOS 13.0, *)) {
        UIUserInterfaceStyle style = self.navigationController.overrideUserInterfaceStyle ?: self.overrideUserInterfaceStyle;
        if (style != UIUserInterfaceStyleUnspecified) {
            navController.overrideUserInterfaceStyle = style;
            rootVC.overrideUserInterfaceStyle = style;
        }
    }
    [self presentViewController:navController animated:YES completion:nil];
}

- (void)tableView:(UITableView *)tableView willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 12 && indexPath.row == 0) {
        cell.separatorInset = UIEdgeInsetsMake(0, tableView.bounds.size.width + 1000, 0, 0);
    }
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    NSLog(@"Selected row at index: %ld", (long)indexPath.section);
    if (indexPath.section == 4 && indexPath.row == 1){
        CountryTable *countryTable = [[CountryTable alloc] init];
        [self presentModalNavWithRoot:countryTable];
    }
    else if (indexPath.section == 4 && indexPath.row == 3){
        NSString *target = @"https://www.tiktok.com/tpp/inapp/pns_product_poseidon/change-region-selector.html";
        NSMutableCharacterSet *allowed = [[NSCharacterSet alphanumericCharacterSet] mutableCopy];
        [allowed addCharactersInString:@"-._~"];
        NSString *encoded = [target stringByAddingPercentEncodingWithAllowedCharacters:allowed];
        NSString *route = [NSString stringWithFormat:@"aweme://webview/?hide_nav_bar=1&use_spark=1&show_loading=1&url=%@", encoded];
        NSURL *url = [NSURL URLWithString:route];
        [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
    }
    else if (indexPath.section == 5 && indexPath.row == 1){
        LiveActions *liveActions = [[LiveActions alloc] init];
        [self presentModalNavWithRoot:liveActions];
    } else if (indexPath.section == 6 && indexPath.row == 1) {
        PlaybackSpeed *playbackSpeed = [[PlaybackSpeed alloc] init];
        [self presentModalNavWithRoot:playbackSpeed];
    }
    else if (indexPath.section == 7 && indexPath.row == 0){
        NSURL *url = [NSURL URLWithString:@"https://github.com/talhaeenss/TweakiTok"];
        if ([[UIApplication sharedApplication] canOpenURL:url]) {
            [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
        }
    }
    else if (indexPath.section == 9 && indexPath.row == 0){
        OfflineVideosLimit *offlineLimit = [[OfflineVideosLimit alloc] init];
        [self presentModalNavWithRoot:offlineLimit];
    }
    else if (indexPath.section == 10 && indexPath.row == 0){
        LabsViewController *labs = [[LabsViewController alloc] init];
        [self presentModalNavWithRoot:labs];
    }
    else if (indexPath.section == 11 && indexPath.row == 0){
        BOOL tr = [BHIManager isTurkish];
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Language / Dil" message:tr ? @"Lütfen mod arayüzü için bir dil seçin:" : @"Please select an interface language:" preferredStyle:UIAlertControllerStyleActionSheet];
        [alert addAction:[UIAlertAction actionWithTitle:@"English" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [BHIManager setLanguage:@"en"];
            self.title = @"TweakiTok Settings";
            self.navigationItem.rightBarButtonItem.title = @"Close";
            [self.staticTable reloadData];
            [BHIManager showRestartNotification];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:@"Türkçe" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [BHIManager setLanguage:@"tr"];
            self.title = @"TweakiTok Ayarları";
            self.navigationItem.rightBarButtonItem.title = @"Kapat";
            [self.staticTable reloadData];
            [BHIManager showRestartNotification];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:tr ? @"İptal" : @"Cancel" style:UIAlertActionStyleCancel handler:nil]];
        if (alert.popoverPresentationController) {
            UITableViewCell *selectedCell = [tableView cellForRowAtIndexPath:indexPath];
            alert.popoverPresentationController.sourceView = selectedCell ?: self.view;
            alert.popoverPresentationController.sourceRect = selectedCell ? selectedCell.bounds : self.view.bounds;
        }
        [self presentViewController:alert animated:YES completion:nil];
    }
    else if (indexPath.section == 12) {
        [tableView deselectRowAtIndexPath:indexPath animated:YES];
        if (indexPath.row == 0) {
            [self exportSettingsButtonTapped:nil];
        } else if (indexPath.row == 1) {
            [self importSettingsButtonTapped:nil];
        }
    }
    else if (indexPath.section == 13) {
        [tableView deselectRowAtIndexPath:indexPath animated:YES];
        if (indexPath.row == 1) {
            [self clearCacheButtonTapped:nil];
        } else if (indexPath.row == 2) {
            [self resetSettingsButtonTapped:nil];
        }
    }
}

- (void)refreshCacheSize {
    __weak typeof(self) weakSelf = self;
    [BHIManager calculateAppCacheSizeWithCompletion:^(unsigned long long totalBytes, NSString *formattedSize) {
        weakSelf.cacheSizeText = formattedSize;
        NSIndexPath *cacheIndexPath = [NSIndexPath indexPathForRow:1 inSection:13];
        if ([weakSelf.staticTable numberOfSections] > 13 && [weakSelf.staticTable numberOfRowsInSection:13] > 1) {
            [weakSelf.staticTable reloadRowsAtIndexPaths:@[cacheIndexPath] withRowAnimation:UITableViewRowAnimationNone];
        }
    }];
}

- (void)clearCacheButtonTapped:(id)sender {
    BOOL tr = [BHIManager isTurkish];
    NSString *sizeDisplay = self.cacheSizeText ?: @"0 KB";
    NSString *message = tr
        ? [NSString stringWithFormat:@"%@ boyutundaki önbellek temizlenecek. Hesabınız ve ayarlarınız korunur.", sizeDisplay]
        : [NSString stringWithFormat:@"This will clear %@ of cached data. Your account and settings will be preserved.", sizeDisplay];
    
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:tr ? @"Önbelleği Temizle" : @"Clear Cache"
                                                                   message:message
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:tr ? @"İptal" : @"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:tr ? @"Temizle" : @"Clear" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
        [BHIManager clearAppCacheWithCompletion:^(unsigned long long freedBytes, NSString *formattedRemainingSize) {
            weakSelf.cacheSizeText = formattedRemainingSize;
            NSIndexPath *cacheIndexPath = [NSIndexPath indexPathForRow:1 inSection:13];
            if ([weakSelf.staticTable numberOfSections] > 13 && [weakSelf.staticTable numberOfRowsInSection:13] > 1) {
                [weakSelf.staticTable reloadRowsAtIndexPaths:@[cacheIndexPath] withRowAnimation:UITableViewRowAnimationAutomatic];
            }
            
            NSByteCountFormatter *formatter = [[NSByteCountFormatter alloc] init];
            formatter.countStyle = NSByteCountFormatterCountStyleFile;
            NSString *freedStr = [formatter stringFromByteCount:(long long)freedBytes];
            NSString *doneMsg = tr
                ? [NSString stringWithFormat:@"Önbellek temizlendi (%@ alan açıldı).", freedStr]
                : [NSString stringWithFormat:@"Cache cleared (%@ freed).", freedStr];
            UIAlertController *doneAlert = [UIAlertController alertControllerWithTitle:tr ? @"Tamamlandı" : @"Done"
                                                                               message:doneMsg
                                                                        preferredStyle:UIAlertControllerStyleAlert];
            [doneAlert addAction:[UIAlertAction actionWithTitle:tr ? @"Tamam" : @"OK" style:UIAlertActionStyleDefault handler:nil]];
            [weakSelf presentViewController:doneAlert animated:YES completion:nil];
        }];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)exportSettingsButtonTapped:(id)sender {
    BOOL tr = [BHIManager isTurkish];
    NSDictionary *exportData = [BHIManager exportSettingsPayload];
    if (!exportData) {
        UIAlertController *err = [UIAlertController alertControllerWithTitle:tr ? @"Hata" : @"Error"
                                                                     message:tr ? @"Ayarlar dışa aktarılamadı." : @"Failed to export settings."
                                                              preferredStyle:UIAlertControllerStyleAlert];
        [err addAction:[UIAlertAction actionWithTitle:tr ? @"Tamam" : @"OK" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:err animated:YES completion:nil];
        return;
    }
    
    NSError *error = nil;
    NSData *jsonData = [NSJSONSerialization dataWithJSONObject:exportData options:NSJSONWritingPrettyPrinted error:&error];
    if (error || !jsonData) {
        UIAlertController *err = [UIAlertController alertControllerWithTitle:tr ? @"Hata" : @"Error"
                                                                     message:tr ? @"JSON verisi oluşturulamadı." : @"Failed to create JSON data."
                                                              preferredStyle:UIAlertControllerStyleAlert];
        [err addAction:[UIAlertAction actionWithTitle:tr ? @"Tamam" : @"OK" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:err animated:YES completion:nil];
        return;
    }
    
    NSDateFormatter *dateFormatter = [[NSDateFormatter alloc] init];
    [dateFormatter setLocale:[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]];
    [dateFormatter setDateFormat:@"dd.MM.yyyy"];
    NSString *dateStr = [dateFormatter stringFromDate:[NSDate date]];
    NSString *fileName = [NSString stringWithFormat:@"TweakiTok-%@.json", dateStr];
    
    NSString *tempPath = [NSTemporaryDirectory() stringByAppendingPathComponent:fileName];
    NSURL *fileURL = [NSURL fileURLWithPath:tempPath];
    [jsonData writeToURL:fileURL atomically:YES];
    
    self.isExportingSettings = YES;
    UIDocumentPickerViewController *picker = nil;
    if (@available(iOS 14.0, *)) {
        picker = [[UIDocumentPickerViewController alloc] initForExportingURLs:@[fileURL] asCopy:YES];
    } else {
        picker = [[UIDocumentPickerViewController alloc] initWithURL:fileURL inMode:UIDocumentPickerModeExportToService];
    }
    picker.delegate = self;
    picker.modalPresentationStyle = UIModalPresentationFormSheet;
    
    if (picker.popoverPresentationController) {
        UIView *sourceView = [sender isKindOfClass:[UIView class]] ? (UIView *)sender : self.view;
        picker.popoverPresentationController.sourceView = sourceView;
        picker.popoverPresentationController.sourceRect = sourceView.bounds;
        picker.popoverPresentationController.permittedArrowDirections = UIPopoverArrowDirectionAny;
    }
    
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)importSettingsButtonTapped:(id)sender {
    self.isExportingSettings = NO;
    UIDocumentPickerViewController *picker = nil;
#if __has_include(<UniformTypeIdentifiers/UniformTypeIdentifiers.h>)
    if (@available(iOS 14.0, *)) {
        UTType *jsonType = [UTType typeWithIdentifier:@"public.json"] ?: UTTypeJSON;
        if (jsonType) {
            picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[jsonType] asCopy:YES];
        }
    }
#endif
    if (!picker) {
        picker = [[UIDocumentPickerViewController alloc] initWithDocumentTypes:@[@"public.json", @"public.text", @"public.plain-text", @"public.item"] inMode:UIDocumentPickerModeImport];
    }
    picker.delegate = self;
    picker.allowsMultipleSelection = NO;
    picker.modalPresentationStyle = UIModalPresentationFormSheet;
    
    if (picker.popoverPresentationController) {
        UIView *sourceView = [sender isKindOfClass:[UIView class]] ? (UIView *)sender : self.view;
        picker.popoverPresentationController.sourceView = sourceView;
        picker.popoverPresentationController.sourceRect = sourceView.bounds;
        picker.popoverPresentationController.permittedArrowDirections = UIPopoverArrowDirectionAny;
    }
    
    [self presentViewController:picker animated:YES completion:nil];
}

#pragma mark - UIDocumentPickerDelegate

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    if (urls.count == 0) return;
    if (self.isExportingSettings) {
        self.isExportingSettings = NO;
        BOOL tr = [BHIManager isTurkish];
        UIAlertController *success = [UIAlertController alertControllerWithTitle:tr ? @"Başarılı" : @"Success"
                                                                         message:tr ? @"Ayarlar başarıyla dışa aktarıldı." : @"Settings exported successfully."
                                                                  preferredStyle:UIAlertControllerStyleAlert];
        [success addAction:[UIAlertAction actionWithTitle:tr ? @"Tamam" : @"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:success animated:YES completion:nil];
        return;
    }
    [self handleImportFromURL:urls.firstObject];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentAtURL:(NSURL *)url {
    if (self.isExportingSettings) {
        self.isExportingSettings = NO;
        BOOL tr = [BHIManager isTurkish];
        UIAlertController *success = [UIAlertController alertControllerWithTitle:tr ? @"Başarılı" : @"Success"
                                                                         message:tr ? @"Ayarlar başarıyla dışa aktarıldı." : @"Settings exported successfully."
                                                                  preferredStyle:UIAlertControllerStyleAlert];
        [success addAction:[UIAlertAction actionWithTitle:tr ? @"Tamam" : @"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:success animated:YES completion:nil];
        return;
    }
    [self handleImportFromURL:url];
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller {
    self.isExportingSettings = NO;
}

- (void)handleImportFromURL:(NSURL *)url {
    BOOL tr = [BHIManager isTurkish];
    BOOL isAccessing = [url startAccessingSecurityScopedResource];
    
    NSFileCoordinator *coordinator = [[NSFileCoordinator alloc] init];
    NSError *coordError = nil;
    __block NSData *data = nil;
    [coordinator coordinateReadingItemAtURL:url options:NSFileCoordinatorReadingWithoutChanges error:&coordError byAccessor:^(NSURL *newURL) {
        data = [NSData dataWithContentsOfURL:newURL];
    }];
    if (!data) {
        data = [NSData dataWithContentsOfURL:url];
    }
    
    if (isAccessing) {
        [url stopAccessingSecurityScopedResource];
    }
    
    if (!data || data.length == 0) {
        UIAlertController *err = [UIAlertController alertControllerWithTitle:tr ? @"Hata" : @"Error"
                                                                     message:tr ? @"Seçilen dosya okunamadı veya boş." : @"Could not read the selected file or file is empty."
                                                              preferredStyle:UIAlertControllerStyleAlert];
        [err addAction:[UIAlertAction actionWithTitle:tr ? @"Tamam" : @"OK" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:err animated:YES completion:nil];
        return;
    }
    
    NSError *jsonError = nil;
    id jsonObj = [NSJSONSerialization JSONObjectWithData:data options:0 error:&jsonError];
    if (jsonError || ![jsonObj isKindOfClass:[NSDictionary class]]) {
        UIAlertController *err = [UIAlertController alertControllerWithTitle:tr ? @"Hata" : @"Error"
                                                                     message:tr ? @"Geçersiz JSON dosyası! Lütfen geçerli bir TweakiTok ayar yedeği seçin." : @"Invalid JSON file! Please select a valid TweakiTok backup."
                                                              preferredStyle:UIAlertControllerStyleAlert];
        [err addAction:[UIAlertAction actionWithTitle:tr ? @"Tamam" : @"OK" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:err animated:YES completion:nil];
        return;
    }
    
    NSUInteger count = [BHIManager importSettingsFromDictionary:(NSDictionary *)jsonObj];
    if (count > 0) {
        [self.staticTable reloadData];
        [BHIManager showRestartNotification];
        
        NSString *msg = tr ? [NSString stringWithFormat:@"%lu ayar başarıyla geri yüklendi. Değişikliklerin etkili olması için uygulamayı yeniden başlatın.", (unsigned long)count] : [NSString stringWithFormat:@"%lu settings restored successfully. Please restart the app for changes to take effect.", (unsigned long)count];
        UIAlertController *success = [UIAlertController alertControllerWithTitle:tr ? @"Başarılı" : @"Success"
                                                                         message:msg
                                                                  preferredStyle:UIAlertControllerStyleAlert];
        [success addAction:[UIAlertAction actionWithTitle:tr ? @"Tamam" : @"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:success animated:YES completion:nil];
    } else {
        UIAlertController *err = [UIAlertController alertControllerWithTitle:tr ? @"Uyarı" : @"Warning"
                                                                     message:tr ? @"Dosyada yüklenebilecek ayar bulunamadı." : @"No recognizable settings found in the file."
                                                              preferredStyle:UIAlertControllerStyleAlert];
        [err addAction:[UIAlertAction actionWithTitle:tr ? @"Tamam" : @"OK" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:err animated:YES completion:nil];
    }
}

- (void)resetSettingsButtonTapped:(id)sender {
    BOOL tr = [BHIManager isTurkish];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:tr ? @"Ayarları Sıfırla" : @"Reset Settings"
                                                                   message:tr ? @"Tüm TweakiTok ayarları varsayılan değerlerine döndürülecek. Emin misiniz?" : @"All TweakiTok settings will be restored to their default values. Are you sure?"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    
    [alert addAction:[UIAlertAction actionWithTitle:tr ? @"İptal" : @"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:tr ? @"Sıfırla" : @"Reset" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
        [BHIManager resetToDefaults];
        [self.staticTable reloadData];
        [BHIManager showRestartNotification];
    }]];
    
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)languageSegmentChanged:(UISegmentedControl *)sender {
    NSString *newLang = sender.selectedSegmentIndex == 1 ? @"tr" : @"en";
    [BHIManager setLanguage:newLang];
    self.title = [BHIManager isTurkish] ? @"TweakiTok Ayarları" : @"TweakiTok Settings";
    self.navigationItem.rightBarButtonItem.title = [BHIManager isTurkish] ? @"Kapat" : @"Close";
    [self.staticTable reloadData];
    [BHIManager showRestartNotification];
}

- (UITableViewCell *)createSwitchCellWithTitle:(NSString *)title Detail:(NSString*)detail Key:(NSString*)key {
    [BHIManager registerSettingKey:key];
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    
    UISwitch *switchView = [[UISwitch alloc] init];
    [cell.contentView addSubview:switchView];
    cell.accessoryView = switchView;
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if ([defaults objectForKey:key] != nil) {
        switchView.on = [defaults boolForKey:key];
    } else if ([key isEqualToString:@"hide_ads"] || [key isEqualToString:@"download_button"] || [key isEqualToString:@"download_story"] || [key isEqualToString:@"live_record_button"] || [key isEqualToString:@"remove_watermark"] || [key isEqualToString:@"upload_hd"] || [key isEqualToString:@"download_cover_image"] || [key isEqualToString:@"follow_status_badge"] || [key isEqualToString:@"show_porgress_bar"] || [key isEqualToString:@"sanitize_links"] || [key isEqualToString:@"disable_screenshot_detection"] || [key isEqualToString:@"remove_elements_button"] || [key isEqualToString:@"copy_comment_without_username"] || [key isEqualToString:@"auto_translate_comments"] || [key isEqualToString:@"download_comment_stickers"]) {
        switchView.on = YES;
    } else {
        switchView.on = NO;
    }
    switchView.accessibilityLabel = key;
    [switchView addTarget:self action:@selector(switchToggled:) forControlEvents:UIControlEventValueChanged];
    
    cell.textLabel.text = title;
    cell.detailTextLabel.numberOfLines = 0;
    cell.detailTextLabel.text = detail;
    cell.detailTextLabel.textColor = [UIColor grayColor];
    return cell;
}

- (void)switchToggled:(UISwitch *)sender {
    NSString *key = sender.accessibilityLabel;
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setBool:sender.isOn forKey:key];
    [defaults synchronize];
    if ([key isEqualToString:@"keep_refresh_rate"]) {
        [[NSNotificationCenter defaultCenter] postNotificationName:@"TweakiTokRefreshRateDidChangeNotification" object:nil];
    }
    [BHIManager showRestartNotification];
}

- (void)textFieldDidEndEditing:(UITextField *)textField {
    if (textField.tag == 1){
        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
        [defaults setObject:textField.text forKey:@"following_count"];
        [defaults synchronize];
        [BHIManager showRestartNotification];
    } else if (textField.tag == 2){
        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
        [defaults setObject:textField.text forKey:@"follower_count"];
        [defaults synchronize];
        [BHIManager showRestartNotification];
    }
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    return YES;
}

@end
