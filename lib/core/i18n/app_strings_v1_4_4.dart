import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

enum AppLanguage {
  system('system', 'ตามระบบ / System'),
  th('th', 'ภาษาไทย'),
  en('en', 'English');

  const AppLanguage(this.code, this.displayName);

  final String code;
  final String displayName;

  static AppLanguage fromCode(String? code) {
    return AppLanguage.values.firstWhere(
      (e) => e.code == code,
      orElse: () => AppLanguage.system,
    );
  }
}

class AppStrings {
  const AppStrings._(this.isThai);

  final bool isThai;

  String get targetLangCode => isThai ? 'th' : 'en';

  factory AppStrings.resolve(AppLanguage lang) {
    if (lang == AppLanguage.th) return const AppStrings._(true);
    if (lang == AppLanguage.en) return const AppStrings._(false);
    final sysLang = PlatformDispatcher.instance.locale.languageCode.toLowerCase();
    return AppStrings._(sysLang == 'th');
  }

  // Navigation
  String get navHome => isThai ? 'หน้าหลัก' : 'Home';
  String get navLibrary => isThai ? 'คลังสื่อ' : 'Library';
  String get navSearch => isThai ? 'ค้นหา' : 'Search';
  String get navRequests => isThai ? 'ขอหนัง' : 'Requests';
  String get navDownloads => isThai ? 'ดาวน์โหลด' : 'Downloads';
  String get navServers => isThai ? 'เซิร์ฟเวอร์' : 'Servers';

  // Common
  String get playNow => isThai ? 'เล่นเลย' : 'Play Now';
  String get resume => isThai ? 'ดูต่อ' : 'Resume';
  String get startOver => isThai ? 'เริ่มใหม่' : 'Start Over';
  String get details => isThai ? 'รายละเอียด' : 'Details';
  String get download => isThai ? 'ดาวน์โหลด' : 'Download';
  String get retry => isThai ? 'ลองใหม่' : 'Retry';
  String get cancel => isThai ? 'ยกเลิก' : 'Cancel';
  String get close => isThai ? 'ปิด' : 'Close';
  String get remove => isThai ? 'ลบออก' : 'Remove';
  String get connect => isThai ? 'เชื่อมต่อ' : 'Connect';
  String get back => isThai ? 'กลับ' : 'Back';
  String get seeAll => isThai ? 'ดูทั้งหมด' : 'See All';
  String get all => isThai ? 'ทั้งหมด' : 'All';
  String get movies => isThai ? 'ภาพยนตร์' : 'Movies';
  String get series => isThai ? 'ซีรีส์' : 'Series';
  String get episodes => isThai ? 'ตอน' : 'Episodes';
  String get minUnit => isThai ? 'นาที' : 'min';

  // Home
  String get welcomeTitle => isThai ? 'ยินดีต้อนรับสู่ Velox' : 'Welcome to Velox';
  String get welcomeSubtitle => isThai
      ? 'เชื่อมต่อเซิร์ฟเวอร์ Emby หรือ Jellyfin เพื่อสตรีมแบบ Direct Play / HLS หรือรับชมไฟล์ที่ดาวน์โหลดไว้แบบออฟไลน์'
      : 'Connect your Emby or Jellyfin server to stream in Direct Play or HLS, or watch your offline downloads.';
  String get addServer => isThai ? 'เพิ่มเซิร์ฟเวอร์' : 'Add Server';
  String get openDownloads => isThai ? 'เปิดไฟล์ดาวน์โหลด' : 'Open Downloads';
  String get continueWatching => isThai ? 'ดูต่อ' : 'Continue Watching';
  String get nextUp => isThai ? 'ตอนถัดไป' : 'Next Up';
  String latestIn(String lib) => isThai ? 'ล่าสุดใน $lib' : 'Latest $lib';
  String get offline => isThai ? 'ออฟไลน์' : 'Offline';
  String serverUnreachable(String name) =>
      isThai ? 'เชื่อมต่อ $name ไม่ได้' : '$name Unreachable';
  String serverUnreachableHint(String name) => isThai
      ? 'ไม่สามารถติดต่อ $name ได้ กรุณาตรวจสอบอินเทอร์เน็ตหรือดูไฟล์ออฟไลน์แทน'
      : 'Cannot reach $name. Check your network or watch offline downloads.';
  String remainingMinutes(int mins) =>
      isThai ? 'เหลือ $mins นาที' : '${mins}m left';

  // Library & Search
  String get sortRecent => isThai ? 'วันที่สร้าง' : 'Date Created';
  String get sortUpdated => isThai ? 'วันที่อัปเดต' : 'Date Updated';
  String get sortPopular => isThai ? 'ยอดนิยม' : 'Most Popular';
  String get sortTitle => isThai ? 'ชื่อเรื่อง (A-Z)' : 'Title (A-Z)';
  String get sortRating => isThai ? 'คะแนน IMDb' : 'IMDb Rating';
  String get sortYear => isThai ? 'ปีที่ผลิต' : 'Release Year';
  String get sortLastPlayed => isThai ? 'วันที่เล่นล่าสุด' : 'Last Played';
  String get sortRandom => isThai ? 'สุ่ม' : 'Random';
  String get tabResume => isThai ? 'เล่นต่อ' : 'Continue';
  String get tabRecent => isThai ? 'เร็วๆ นี้' : 'Recent';
  String get tabGenres => isThai ? 'ประเภท' : 'Genres';
  String get tabFavorites => isThai ? 'ที่ชอบ' : 'Favorites';
  String get viewStyleTitle => isThai ? 'สไตล์' : 'View Style';
  String get stylePoster => isThai ? 'โปสเตอร์' : 'Poster';
  String get styleBackdrop => isThai ? 'ภาพพื้นหลัง' : 'Backdrop';
  String get shuffleTooltip => isThai ? 'สุ่มเรื่อง' : 'Shuffle';
  String get clearGenre => isThai ? 'ล้างประเภท' : 'All Genres';
  String get top10Title => isThai ? 'Top 10 ยอดนิยมจากเซิร์ฟเวอร์' : 'Server Top 10';
  String get rankByPopular => isThai ? 'ยอดนิยม' : 'Popular';
  String get rankByRating => isThai ? 'คะแนนสูงสุด' : 'Top Rated';
  String get switchServerQuick =>
      isThai ? 'สลับเซิร์ฟเวอร์ด่วน' : 'Quick Switch Server';
  String get favoritesTitle => isThai ? 'รายการโปรด' : 'Favorites';
  String get noFavoritesYet => isThai
      ? 'ยังไม่มีรายการโปรด กดรูปหัวใจในหน้ารายละเอียดเพื่อบันทึกไว้ที่นี่'
      : 'No favorites yet. Tap the heart icon on any title to save it here.';
  String versionsBadge(int n) => isThai ? '$n เวอร์ชัน' : '$n versions';
  String episodesCount(int n) => isThai ? '$n ตอน' : '$n eps';
  String seasonsCount(int n) => isThai ? '$n ซีซัน' : '$n seasons';
  String get moreLabel => isThai ? 'เพิ่มเติม' : 'More';
  String get selectAudio => isThai ? 'เสียง' : 'Audio';
  String get selectSubtitle => isThai ? 'ซับไตเติล' : 'Subtitles';
  String get selectVersion => isThai ? 'เวอร์ชันไฟล์' : 'Version';
  String get connectServerCta =>
      isThai ? 'เชื่อมต่อเซิร์ฟเวอร์' : 'Connect a Server';
  String get noLibraries =>
      isThai ? 'ไม่พบคลังสื่อในเซิร์ฟเวอร์' : 'No media libraries found.';
  String get emptyLibrary =>
      isThai ? 'ยังไม่มีรายการในคลังนี้' : 'Library is empty.';
  String get searchHint => isThai
      ? 'ค้นหาภาพยนตร์ ซีรีส์ หรือตอน...'
      : 'Search movies, series, episodes...';
  String get searchPrompt => isThai
      ? 'พิมพ์ชื่อเรื่องเพื่อค้นหาข้ามทุกเซิร์ฟเวอร์ Emby / Jellyfin'
      : 'Type a title to search across your Emby / Jellyfin servers';
  String get noMatches => isThai ? 'ไม่พบรายการที่ตรงกัน' : 'No matches found';
  String itemsCount(int n) => isThai ? '$n รายการ' : '$n items';
  String get allServers => isThai ? 'ทุกเซิร์ฟเวอร์' : 'All Servers';
  String get activeServerOnly =>
      isThai ? 'เฉพาะเซิร์ฟเวอร์นี้' : 'Active Server Only';
  String get searchHistory => isThai ? 'ประวัติการค้นหา' : 'Recent Searches';
  String get clearHistory => isThai ? 'ล้างทั้งหมด' : 'Clear All';
  String availableOnServers(int count) =>
      isThai ? 'มีใน $count เซิร์ฟเวอร์' : 'On $count servers';
  String get chooseServerToOpen =>
      isThai ? 'เลือกเซิร์ฟเวอร์ที่ต้องการเปิด' : 'Choose server to open';
  String searchingAcrossServers(int count) => isThai
      ? 'กำลังค้นหาใน $count เซิร์ฟเวอร์...'
      : 'Searching across $count servers...';

  // Detail & Translation
  String get versionLabel => isThai ? 'เวอร์ชันไฟล์' : 'VERSION';
  String get watched => isThai ? 'ดูแล้ว' : 'Watched';
  String get markWatched => isThai ? 'ดูแล้ว' : 'Mark Watched';
  String get markedWatchedMsg =>
      isThai ? 'ทำเครื่องหมายว่าดูแล้ว' : 'Marked as watched';
  String get unmarkedWatchedMsg =>
      isThai ? 'ยกเลิกสถานะดูแล้ว' : 'Marked as unwatched';
  String get favorite => isThai ? 'โปรด' : 'Favorite';
  String get addedFavoriteMsg =>
      isThai ? 'เพิ่มในรายการโปรดแล้ว' : 'Added to favorites';
  String get removedFavoriteMsg =>
      isThai ? 'นำออกจากรายการโปรดแล้ว' : 'Removed from favorites';
  String queuedDownload(String name) => isThai
      ? 'เพิ่ม "$name" เข้าคิวดาวน์โหลดแล้ว'
      : 'Queued "$name" for offline download';
  String get castAndCrew => isThai ? 'นักแสดงและทีมงาน' : 'Cast & Crew';
  String get readMore => isThai ? 'อ่านเพิ่มเติม' : 'Read more';
  String get showLess => isThai ? 'ย่อลง' : 'Show less';
  String get translatingOverview =>
      isThai ? 'กำลังแปลเรื่องย่อ...' : 'Translating synopsis...';
  String get showOriginal => isThai ? 'ดูต้นฉบับ' : 'Show Original';
  String get showTranslated => isThai ? 'แปลเป็นไทย' : 'Translate';
  String get translatedBadge => isThai ? 'แปลอัตโนมัติ' : 'Auto-translated';

  // Requests (Seerr / Jellyseerr)
  String get requestsTitle => isThai ? 'ขอหนัง / ซีรีส์' : 'Media Requests';
  String get trending => isThai ? 'กำลังมาแรง' : 'Trending';
  String get myRequests => isThai ? 'คำขอของฉัน' : 'My Requests';
  String get searchRequestsHint =>
      isThai ? 'ค้นหาหนังหรือซีรีส์ที่ต้องการขอ...' : 'Search movies or TV to request...';
  String get requestBtn => isThai ? 'ขอเรื่องนี้' : 'Request';
  String get requestSuccess =>
      isThai ? 'ส่งคำขอสำเร็จแล้ว' : 'Request submitted successfully';
  String get statusAvailable => isThai ? 'มีให้ดูแล้ว' : 'Available';
  String get statusPartial => isThai ? 'มีบางตอน' : 'Partially Available';
  String get statusProcessing => isThai ? 'กำลังดาวน์โหลด' : 'Processing';
  String get statusPending => isThai ? 'รออนุมัติ' : 'Pending';
  String get statusDeclined => isThai ? 'ถูกปฏิเสธ' : 'Declined';
  String get seerrLoginTitle =>
      isThai ? 'เข้าสู่ระบบขอหนัง' : 'Sign In to Request Server';
  String get seerrLoginHint => isThai
      ? 'ใช้บัญชี Emby เดียวกันหรือกรอก API Key เพื่อดูรายการและส่งคำขอหนัง'
      : 'Sign in with your Emby account or API Key to browse and submit requests.';
  String get seerrAuthEmby => isThai ? 'บัญชี Emby' : 'Emby Account';
  String get seerrAuthApiKey => isThai ? 'API Key' : 'API Key';
  String get seerrApiKeyLabel => isThai ? 'API Key จากหน้าตั้งค่า Seerr' : 'Seerr API Key';
  String get seerrSignIn => isThai ? 'เข้าสู่ระบบ' : 'Sign In';
  String get seerrSignOut => isThai ? 'ออกจากระบบ' : 'Sign Out';
  String get seerrSignedIn => isThai ? 'เข้าสู่ระบบแล้ว' : 'Signed in';
  String get seerrLoginRequired => isThai
      ? 'กรุณาเข้าสู่ระบบเซิร์ฟเวอร์ขอหนังก่อน'
      : 'Please sign in to the request server first';
  String get noRequestsYet =>
      isThai ? 'ยังไม่มีรายการที่ขอไว้' : 'No requests yet';

  // Downloads
  String get noDownloadsTitle =>
      isThai ? 'ยังไม่มีไฟล์ดาวน์โหลด' : 'No Offline Downloads Yet';
  String get noDownloadsHint => isThai
      ? 'เปิดหน้าหนังหรือซีรีส์แล้วกด "ดาวน์โหลด" เพื่อเก็บไว้ดูออฟไลน์พร้อมซับไตเติล'
      : 'Open any movie or episode and tap Download to watch offline with subtitles.';
  String get syncNow => isThai ? 'ซิงก์ประวัติตอนนี้' : 'Sync Progress Now';
  String syncedToast(int count) => isThai
      ? 'ซิงก์ประวัติการดู $count รายการขึ้นเซิร์ฟเวอร์แล้ว'
      : 'Synced $count offline item(s) to server';
  String get pendingSyncBadge => isThai ? 'รอซิงก์' : 'Pending Sync';

  // Servers & Settings
  String get myServers => isThai ? 'เซิร์ฟเวอร์ของฉัน' : 'My Servers';
  String get appSettings => isThai ? 'การตั้งค่าแอป' : 'App Settings';
  String get languageTitle => isThai ? 'ภาษา / Language' : 'Language';
  String get chooseLanguage => isThai ? 'เลือกภาษาของแอป' : 'Choose App Language';
  String get autoTranslateTitle =>
      isThai ? 'แปลเรื่องย่ออัตโนมัติ' : 'Auto-Translate Synopsis';
  String get autoTranslateSubtitle => isThai
      ? 'แปลเรื่องย่อให้ตรงกับภาษาแอปอัตโนมัติพร้อมแคชในเครื่อง'
      : 'Automatically translate overview to match app language';
  String get hereBadge => isThai ? 'กำลังใช้' : 'Active';
  String get checkUpdateTitle => isThai ? 'ตรวจสอบอัปเดต' : 'Check for Updates';
  String get upToDatePrefix =>
      isThai ? 'ใช้เวอร์ชันล่าสุดแล้ว' : 'You are up to date';
  String get connectEmbyJellyfin =>
      isThai ? 'เชื่อมต่อ Emby หรือ Jellyfin' : 'Connect to Emby or Jellyfin';
  String get addFirstServer =>
      isThai ? 'เพิ่มเซิร์ฟเวอร์แรกของคุณ' : 'Add Your First Server';
  String get activeBadge => isThai ? 'ใช้งานอยู่' : 'Active';
  String get removeServerTitle =>
      isThai ? 'ลบเซิร์ฟเวอร์นี้?' : 'Remove server?';
  String removeServerBody(String name) => isThai
      ? 'ลบ "$name" ออกจากรายการเซิร์ฟเวอร์? ไฟล์ที่ดาวน์โหลดไว้ในเครื่องจะยังคงอยู่ครบ'
      : 'Remove "$name" from your server list? Downloaded offline files will remain on your device.';
  String get addServerDialogTitle =>
      isThai ? 'เพิ่มเซิร์ฟเวอร์ Emby / Jellyfin' : 'Add Emby / Jellyfin Server';
  String get serverUrlLabel => isThai ? 'ลิงก์เซิร์ฟเวอร์ (URL)' : 'Server URL';
  String get displayNameLabel =>
      isThai ? 'ชื่อที่แสดง (ไม่บังคับ)' : 'Display Name (optional)';
  String get usernameLabel => isThai ? 'ชื่อผู้ใช้' : 'Username';
  String get passwordLabel => isThai ? 'รหัสผ่าน' : 'Password';
  String get allowSelfSigned => isThai
      ? 'อนุญาตใบรับรอง HTTPS แบบ Self-Signed'
      : 'Allow self-signed HTTPS certificate';

  // Player
  String get audio => isThai ? 'เสียง' : 'Audio';
  String get subtitles => isThai ? 'ซับไตเติล' : 'Subtitles';
  String get chapters => isThai ? 'บท' : 'Chapters';
  String get quality => isThai ? 'คุณภาพ' : 'Quality';
  String get speed => isThai ? 'ความเร็ว' : 'Speed';
  String get prevEp => isThai ? 'ตอนก่อนหน้า' : 'Prev Ep';
  String get nextEp => isThai ? 'ตอนถัดไป' : 'Next Ep';
  String get sleepTimer => isThai ? 'ตั้งเวลาปิด (Sleep Timer)' : 'Sleep Timer';
  String get sleepOff => isThai ? 'ปิด' : 'Off';
  String sleepMinutes(int mins) => isThai ? '$mins นาที' : '$mins min';
  String get mediaInfo => isThai ? 'ข้อมูลสื่อ' : 'Media Info';
  String get subtitleScale => isThai ? 'ขนาดคำบรรยาย' : 'Subtitle Size';
  String get subtitleDelay => isThai ? 'เลื่อนเวลาคำบรรยาย' : 'Subtitle Delay';
  String get videoAspect => isThai ? 'ปรับขนาดวิดีโอ' : 'Video Aspect';
  String get noWorksFound => isThai ? 'ไม่พบผลงานบนเซิร์ฟเวอร์นี้' : 'No titles found on this server';
  String get skipIntro => isThai ? 'ข้าม Intro' : 'Skip Intro';
  String get skippedIntro => isThai ? 'ข้าม Intro แล้ว' : 'Skipped Intro';
  String get skipCredits => isThai ? 'ข้ามเครดิต' : 'Skip Credits';
  String get skippedCredits => isThai ? 'ข้ามเครดิตแล้ว' : 'Skipped Credits';
  String get subOff => isThai ? 'ปิดซับ' : 'Off';
  String get subSmall => isThai ? 'เล็ก' : 'Small';
  String get subMedium => isThai ? 'กลาง (Yamby)' : 'Medium (Yamby)';
  String get subLarge => isThai ? 'ใหญ่' : 'Large';
  String get aspectFit => isThai ? 'พอดีจอ' : 'Fit';
  String get aspectFill => isThai ? 'เต็มจอ' : 'Fill';
  String get aspectStretch => isThai ? 'ยืดเต็ม' : 'Stretch';
  String get brightness => isThai ? 'ความสว่าง' : 'Brightness';
  String get volume => isThai ? 'ระดับเสียง' : 'Volume';
  String get pipUnsupported =>
      isThai ? 'อุปกรณ์นี้ไม่รองรับ PiP' : 'PiP not supported on this device';
  String nextEpIn(int sec) =>
      isThai ? 'ตอนถัดไปใน $sec วินาที' : 'Next episode in ${sec}s';
  String get playNext => isThai ? 'เล่นตอนถัดไป' : 'Play Next';
  String get offlineDirectPlay =>
      isThai ? 'เล่นออฟไลน์ • Direct Play' : 'Offline Direct Play';

  // Update Dialog
  String get newVersionBadge => isThai ? 'มีเวอร์ชันใหม่' : 'New Version';
  String get downloadAndInstall =>
      isThai ? 'ดาวน์โหลดและติดตั้งเลย' : 'Download & Install';
  String get retryDownload =>
      isThai ? 'ลองดาวน์โหลดอีกครั้ง' : 'Retry Download';
  String get later => isThai ? 'ไว้ทีหลัง' : 'Later';
  String downloadingPct(int pct) =>
      isThai ? 'กำลังดาวน์โหลด $pct%' : 'Downloading $pct%';
}

class AppLanguageNotifierV144 extends Notifier<AppLanguage> {
  static const _settingKey = 'app_language';

  @override
  AppLanguage build() {
    _loadSaved();
    return AppLanguage.system;
  }

  Future<void> _loadSaved() async {
    try {
      final saved =
          await ref.read(appDatabaseProvider).getSetting(_settingKey);
      if (saved != null) {
        state = AppLanguage.fromCode(saved);
      }
    } catch (_) {}
  }

  Future<void> setLanguage(AppLanguage lang) async {
    state = lang;
    try {
      await ref
          .read(appDatabaseProvider)
          .setSetting(_settingKey, lang.code);
    } catch (_) {}
  }
}

class AutoTranslateOverviewNotifierV144 extends Notifier<bool> {
  static const _settingKey = 'auto_translate_overview';

  @override
  bool build() {
    _loadSaved();
    return true;
  }

  Future<void> _loadSaved() async {
    try {
      final saved =
          await ref.read(appDatabaseProvider).getSetting(_settingKey);
      if (saved != null) {
        state = saved != 'false';
      }
    } catch (_) {}
  }

  Future<void> setEnabled(bool enabled) async {
    state = enabled;
    try {
      await ref
          .read(appDatabaseProvider)
          .setSetting(_settingKey, enabled ? 'true' : 'false');
    } catch (_) {}
  }
}

final appLanguageProviderV144 =
    NotifierProvider<AppLanguageNotifierV144, AppLanguage>(
  AppLanguageNotifierV144.new,
);

final autoTranslateOverviewProviderV144 =
    NotifierProvider<AutoTranslateOverviewNotifierV144, bool>(
  AutoTranslateOverviewNotifierV144.new,
);

final appStringsProviderV144 = Provider<AppStrings>((ref) {
  final lang = ref.watch(appLanguageProviderV144);
  return AppStrings.resolve(lang);
});
