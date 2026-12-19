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
  String get sortRecent => isThai ? 'เพิ่มล่าสุด' : 'Recently Added';
  String get sortTitle => isThai ? 'ชื่อ (A-Z)' : 'Title (A-Z)';
  String get sortRating => isThai ? 'คะแนนสูงสุด' : 'Highest Rated';
  String get sortYear => isThai ? 'ปีที่ฉาย' : 'Release Year';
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
      ? 'พิมพ์ชื่อเรื่องเพื่อค้นหาในเซิร์ฟเวอร์ Emby / Jellyfin'
      : 'Type a title to search your Emby or Jellyfin library';
  String get noMatches => isThai ? 'ไม่พบรายการที่ตรงกัน' : 'No matches found';
  String itemsCount(int n) => isThai ? '$n รายการ' : '$n items';

  // Detail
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
  String get checkUpdateTitle => isThai ? 'ตรวจสอบอัปเดต' : 'Check for Updates';
  String get upToDatePrefix =>
      isThai ? 'ใช้เวอร์ชันล่าสุดแล้ว' : 'You are up to date';
  String get aboutAndLicense =>
      isThai ? 'เกี่ยวกับแอปและไลเซนส์' : 'About & Licenses';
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
  String get nextEp => isThai ? 'ตอนถัดไป' : 'Next Ep';
  String get skipIntro => isThai ? 'ข้าม Intro' : 'Skip Intro';
  String get skippedIntro => isThai ? 'ข้าม Intro แล้ว' : 'Skipped Intro';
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

class AppLanguageNotifierV5 extends Notifier<AppLanguage> {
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

final appLanguageProviderV5 =
    NotifierProvider<AppLanguageNotifierV5, AppLanguage>(
  AppLanguageNotifierV5.new,
);

final appStringsProviderV5 = Provider<AppStrings>((ref) {
  final lang = ref.watch(appLanguageProviderV5);
  return AppStrings.resolve(lang);
});
