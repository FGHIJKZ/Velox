import 'dart:convert';
import 'dart:io';

import '../storage/app_database_v1_4_3.dart';

class OverviewTranslatorV6 {
  OverviewTranslatorV6({
    required this.db,
    Future<String?> Function(Uri uri)? fetcher,
  }) : _fetcher = fetcher ?? _defaultHttpGet;

  final AppDatabase db;
  final Future<String?> Function(Uri uri) _fetcher;

  static final RegExp _thaiRegex = RegExp(r'[\u0E00-\u0E7F]');

  static bool containsThai(String text) => _thaiRegex.hasMatch(text);

  static bool needsTranslation(String text, {required String targetLang}) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return false;
    final hasThai = containsThai(trimmed);
    if (targetLang == 'th') return !hasThai;
    if (targetLang == 'en') return hasThai;
    return false;
  }

  /// Fast deterministic 64-bit FNV-1a hex key for caching translations.
  static String cacheKeyFor(String text) {
    var hash = 0x811c9dc5;
    final units = utf8.encode(text);
    for (final b in units) {
      hash ^= b;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return '${units.length}_${hash.toRadixString(16)}';
  }

  Future<String?> translate(
    String text, {
    required String targetLang,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;

    final key = '${targetLang}_${cacheKeyFor(trimmed)}';
    try {
      final cached = await db.getTranslation(key);
      if (cached != null && cached.isNotEmpty) return cached;
    } catch (_) {}

    final uri = Uri.https(
      'translate.googleapis.com',
      '/translate_a/single',
      {
        'client': 'gtx',
        'sl': 'auto',
        'tl': targetLang,
        'dt': 't',
        'q': trimmed,
      },
    );

    try {
      final raw = await _fetcher(uri);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! List || decoded.isEmpty || decoded[0] is! List) {
        return null;
      }
      final buffer = StringBuffer();
      for (final seg in decoded[0] as List) {
        if (seg is List && seg.isNotEmpty && seg[0] is String) {
          buffer.write(seg[0] as String);
        }
      }
      final result = buffer.toString().trim();
      if (result.isEmpty) return null;
      try {
        await db.saveTranslation(key, result);
      } catch (_) {}
      return result;
    } catch (_) {
      return null;
    }
  }

  static Future<String?> _defaultHttpGet(Uri uri) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.userAgentHeader, 'Velox/1.3');
      final res = await req.close().timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      return await res.transform(utf8.decoder).join();
    } finally {
      client.close(force: true);
    }
  }
}
