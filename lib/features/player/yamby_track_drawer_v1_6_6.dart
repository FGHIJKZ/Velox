import 'package:material_ui/material_ui.dart';

/// A single row rendered in the Yamby-style auto-height floating track popup.
class YambyTrackOption<T> {
  const YambyTrackOption({
    required this.value,
    required this.primaryLabel,
    this.secondaryLabel,
    required this.selected,
  });

  final T value;
  final String primaryLabel;
  final String? secondaryLabel;
  final bool selected;
}

/// Maps ISO-639 codes or track titles to clean localized language names
/// matching Yamby's 2-line track list (e.g. `ไทย (subrip)` / `Thai`).
String localizeTrackLanguage(
  String? langCode, {
  String? fallbackTitle,
  required bool isThai,
}) {
  final code = (langCode ?? '').trim().toLowerCase();
  final rawTitle = (fallbackTitle ?? '').trim().toLowerCase();

  String? matchKey;
  if (code == 'th' || code == 'tha' || code.startsWith('th-')) {
    matchKey = 'th';
  } else if (code == 'en' || code == 'eng' || code.startsWith('en-')) {
    matchKey = 'en';
  } else if (code == 'zh' ||
      code == 'chi' ||
      code == 'zho' ||
      code == 'cmn' ||
      code == 'yue' ||
      code.startsWith('zh-')) {
    matchKey = 'zh';
  } else if (code == 'ja' || code == 'jpn' || code.startsWith('ja-')) {
    matchKey = 'ja';
  } else if (code == 'ko' || code == 'kor' || code.startsWith('ko-')) {
    matchKey = 'ko';
  } else if (code == 'id' || code == 'ind' || code.startsWith('id-')) {
    matchKey = 'id';
  } else if (code == 'ms' || code == 'msa' || code == 'may') {
    matchKey = 'ms';
  } else if (code == 'vi' || code == 'vie' || code.startsWith('vi-')) {
    matchKey = 'vi';
  } else if (code == 'pt' || code == 'por' || code.startsWith('pt-')) {
    matchKey = 'pt';
  } else if (code == 'fr' || code == 'fre' || code == 'fra') {
    matchKey = 'fr';
  } else if (code == 'es' || code == 'spa' || code.startsWith('es-')) {
    matchKey = 'es';
  } else if (code == 'ar' || code == 'ara' || code.startsWith('ar-')) {
    matchKey = 'ar';
  } else if (code == 'de' || code == 'ger' || code == 'deu') {
    matchKey = 'de';
  } else if (code == 'it' || code == 'ita') {
    matchKey = 'it';
  } else if (code == 'ru' || code == 'rus') {
    matchKey = 'ru';
  } else if (code == 'hi' || code == 'hin') {
    matchKey = 'hi';
  } else if (code == 'tr' || code == 'tur') {
    matchKey = 'tr';
  } else if (code == 'nl' || code == 'dut' || code == 'nld') {
    matchKey = 'nl';
  } else if (code == 'pl' || code == 'pol') {
    matchKey = 'pl';
  } else if (code == 'fil' || code == 'tgl' || code == 'tl') {
    matchKey = 'fil';
  }

  if (matchKey == null && rawTitle.isNotEmpty) {
    if (rawTitle.contains('thai') || rawTitle.contains('ไทย')) {
      matchKey = 'th';
    } else if (rawTitle.contains('chinese') ||
        rawTitle.contains('mandarin') ||
        rawTitle.contains('cantonese') ||
        rawTitle.contains('中文') ||
        rawTitle.contains('简体') ||
        rawTitle.contains('繁體')) {
      matchKey = 'zh';
    } else if (rawTitle.contains('japanese') || rawTitle.contains('日本語')) {
      matchKey = 'ja';
    } else if (rawTitle.contains('korean') || rawTitle.contains('한국어')) {
      matchKey = 'ko';
    } else if (rawTitle.contains('indonesia')) {
      matchKey = 'id';
    } else if (rawTitle.contains('malay')) {
      matchKey = 'ms';
    } else if (rawTitle.contains('vietnam')) {
      matchKey = 'vi';
    } else if (rawTitle.contains('portug')) {
      matchKey = 'pt';
    } else if (rawTitle.contains('french') || rawTitle.contains('français')) {
      matchKey = 'fr';
    } else if (rawTitle.contains('spanish') || rawTitle.contains('español')) {
      matchKey = 'es';
    } else if (rawTitle.contains('arabic')) {
      matchKey = 'ar';
    } else if (rawTitle.contains('english')) {
      matchKey = 'en';
    } else if (rawTitle.contains('german') || rawTitle.contains('deutsch')) {
      matchKey = 'de';
    } else if (rawTitle.contains('italian')) {
      matchKey = 'it';
    } else if (rawTitle.contains('russian')) {
      matchKey = 'ru';
    }
  }

  const thNames = <String, String>{
    'th': 'ไทย',
    'en': 'อังกฤษ',
    'zh': 'จีน',
    'ja': 'ญี่ปุ่น',
    'ko': 'เกาหลี',
    'id': 'อินโดนีเซีย',
    'ms': 'มาเลย์',
    'vi': 'เวียดนาม',
    'pt': 'โปรตุเกส',
    'fr': 'ฝรั่งเศส',
    'es': 'สเปน',
    'ar': 'อาหรับ',
    'de': 'เยอรมัน',
    'it': 'อิตาลี',
    'ru': 'รัสเซีย',
    'hi': 'ฮินดี',
    'tr': 'ตุรกี',
    'nl': 'ดัตช์',
    'pl': 'โปแลนด์',
    'fil': 'ฟิลิปปินส์',
  };

  const enNames = <String, String>{
    'th': 'Thai',
    'en': 'English',
    'zh': 'Chinese',
    'ja': 'Japanese',
    'ko': 'Korean',
    'id': 'Indonesian',
    'ms': 'Malay',
    'vi': 'Vietnamese',
    'pt': 'Portuguese',
    'fr': 'French',
    'es': 'Spanish',
    'ar': 'Arabic',
    'de': 'German',
    'it': 'Italian',
    'ru': 'Russian',
    'hi': 'Hindi',
    'tr': 'Turkish',
    'nl': 'Dutch',
    'pl': 'Polish',
    'fil': 'Filipino',
  };

  if (matchKey != null) {
    return (isThai ? thNames[matchKey] : enNames[matchKey])!;
  }
  if (code.isNotEmpty && code != 'und') return code.toUpperCase();
  return isThai ? 'ไม่ระบุภาษา' : 'Unknown';
}

String normalizeTrackCodec(String? rawCodec) {
  final c = (rawCodec ?? '').trim().toLowerCase();
  if (c.isEmpty) return '';
  if (c.contains('subrip') || c == 'srt' || c == 'application/x-subrip') {
    return 'subrip';
  }
  if (c.contains('ass') || c.contains('ssa')) return 'ass';
  if (c.contains('pgs')) return 'pgs';
  if (c.contains('vtt')) return 'vtt';
  if (c.contains('dvd')) return 'dvdsub';
  if (c.contains('eac3') || c.contains('ec-3')) return 'eac3';
  if (c.contains('ac3') || c.contains('ac-3')) return 'ac3';
  if (c.contains('aac') || c.contains('mp4a')) return 'aac';
  if (c.contains('dts')) return 'dts';
  if (c.contains('truehd')) return 'truehd';
  if (c.contains('flac')) return 'flac';
  if (c.contains('opus')) return 'opus';
  if (c.contains('mp3') || c.contains('mpeg')) return 'mp3';
  if (c.contains('/')) return c.split('/').last;
  return c;
}

({String primary, String? secondary}) formatYambyTrackLabels({
  required String? language,
  required String? title,
  required String? codec,
  required bool isThai,
  String? fallbackLabel,
}) {
  final langLabel = localizeTrackLanguage(
    language,
    fallbackTitle: title,
    isThai: isThai,
  );
  final cleanCodec = normalizeTrackCodec(codec);
  final primary =
      cleanCodec.isNotEmpty ? '$langLabel ($cleanCodec)' : langLabel;

  final cleanTitle = (title ?? '').trim();
  String? secondary;
  if (cleanTitle.isNotEmpty &&
      cleanTitle.toLowerCase() != primary.toLowerCase() &&
      cleanTitle.toLowerCase() != langLabel.toLowerCase()) {
    secondary = cleanTitle;
  } else if (fallbackLabel != null &&
      fallbackLabel.trim().isNotEmpty &&
      fallbackLabel.trim().toLowerCase() != primary.toLowerCase()) {
    secondary = fallbackLabel.trim();
  }
  return (primary: primary, secondary: secondary);
}

/// Opens a Yamby-style auto-height floating popup above the bottom-right
/// audio/subtitle buttons so short track lists stay compact and the OSD
/// stays visible behind the menu.
Future<void> showYambyTrackDrawer<T>({
  required BuildContext context,
  required List<YambyTrackOption<T>> options,
  required ValueChanged<T> onSelected,
}) async {
  const activeColor = Color(0xFF93C5FD);
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: const Color(0x18000000),
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (dialogCtx, _, _) {
      final size = MediaQuery.sizeOf(dialogCtx);
      final popupWidth = (size.width * 0.31).clamp(236.0, 276.0);
      final maxHeight = (size.height * 0.78).clamp(220.0, 520.0);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 42, 68),
          child: Align(
            alignment: Alignment.bottomRight,
            child: Material(
              color: const Color(0xF01B1F27),
              elevation: 14,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: Container(
                width: popupWidth,
                constraints: BoxConstraints(maxHeight: maxHeight),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0x24FFFFFF),
                    width: 0.7,
                  ),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  itemCount: options.length,
                  separatorBuilder: (_, _) => const Divider(
                    height: 1,
                    thickness: 0.6,
                    color: Color(0x1CFFFFFF),
                  ),
                  itemBuilder: (_, idx) {
                    final opt = options[idx];
                    final selected = opt.selected;
                    return InkWell(
                      onTap: () {
                        Navigator.of(dialogCtx).pop();
                        onSelected(opt.value);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 24,
                              child: selected
                                  ? const Icon(
                                      Icons.check_rounded,
                                      size: 17,
                                      color: activeColor,
                                    )
                                  : const SizedBox.shrink(),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    opt.primaryLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      height: 1.25,
                                      fontWeight: selected
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: selected
                                          ? activeColor
                                          : Colors.white
                                              .withValues(alpha: 0.94),
                                    ),
                                  ),
                                  if (opt.secondaryLabel != null &&
                                      opt.secondaryLabel!.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      opt.secondaryLabel!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        height: 1.2,
                                        fontWeight: FontWeight.w400,
                                        color: selected
                                            ? activeColor.withValues(
                                                alpha: 0.85,
                                              )
                                            : const Color(0xFF9BA3B4),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (_, anim, _, child) {
      final curved = CurvedAnimation(
        parent: anim,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
          alignment: Alignment.bottomRight,
          child: child,
        ),
      );
    },
  );
}
