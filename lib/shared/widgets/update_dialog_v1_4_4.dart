import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v7.dart';
import '../../core/i18n/app_strings_v1_4_4.dart';
import '../../core/services/update_checker_v1_4_4.dart';
import 'glass_components_v3.dart';

class UpdateNoteSection {
  const UpdateNoteSection({required this.title, required this.items});

  final String title;
  final List<String> items;
}

List<UpdateNoteSection> parseUpdateNotes(String raw) {
  final lines = raw
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
  if (lines.isEmpty) {
    return const [
      UpdateNoteSection(
        title: 'ปรับปรุง',
        items: ['ปรับปรุงประสิทธิภาพและความเสถียรโดยรวม'],
      ),
    ];
  }

  final sections = <UpdateNoteSection>[];
  String currentTitle = 'สิ่งใหม่ในเวอร์ชันนี้';
  var currentItems = <String>[];

  bool isHeading(String line) {
    final clean = line.replaceAll(':', '').trim();
    const headings = {
      'เพิ่มใหม่',
      'ปรับปรุง',
      'แก้ไข',
      'Added',
      'Improved',
      'Fixed',
    };
    return headings.contains(clean);
  }

  for (final line in lines) {
    if (isHeading(line)) {
      if (currentItems.isNotEmpty) {
        sections.add(UpdateNoteSection(title: currentTitle, items: currentItems));
      }
      currentTitle = line.replaceAll(':', '').trim();
      currentItems = <String>[];
    } else {
      final bullet = line.replaceFirst(RegExp(r'^[•\-\*]\s*'), '').trim();
      if (bullet.isNotEmpty) currentItems.add(bullet);
    }
  }
  if (currentItems.isNotEmpty) {
    sections.add(UpdateNoteSection(title: currentTitle, items: currentItems));
  }
  return sections;
}

class UpdateDialogV144 extends ConsumerWidget {
  const UpdateDialogV144({super.key, required this.update});

  final AppUpdateInfoV144 update;

  Color _badgeColor(String title) {
    switch (title) {
      case 'เพิ่มใหม่':
      case 'Added':
        return const Color(0xFF16A34A);
      case 'แก้ไข':
      case 'Fixed':
        return const Color(0xFFEA580C);
      case 'ปรับปรุง':
      case 'Improved':
        return const Color(0xFF2563EB);
      default:
        return VeloxColors.accent;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProviderV144);
    final state = ref.watch(appUpdateProviderV144);
    final downloading = state.downloading;
    final progress = state.progress.clamp(0.0, 1.0);
    final pct = (progress * 100).round();
    final err = state.error;
    final sections = parseUpdateNotes(update.notes);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: GlassBox(
          borderRadius: 24,
          color: const Color(0xEC11131C),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 4,
                decoration:
                    const BoxDecoration(gradient: VeloxColors.accentGradient),
              ),
              Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            gradient: VeloxColors.accentGradient,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 30,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Velox v${update.versionName}',
                                style: const TextStyle(
                                  color: VeloxColors.foreground,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 19,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  PillTag(
                                    label:
                                        'v${UpdateCheckerV144.currentVersionName} → v${update.versionName}',
                                    textColor: VeloxColors.mutedForeground,
                                  ),
                                  PillTag(
                                    label: s.newVersionBadge,
                                    color: VeloxColors.accent,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 240),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: VeloxColors.background.withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white10),
                      ),
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (var sIdx = 0;
                                sIdx < sections.length;
                                sIdx++) ...[
                              if (sIdx > 0) const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: _badgeColor(sections[sIdx].title)
                                      .withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: _badgeColor(sections[sIdx].title)
                                        .withValues(alpha: 0.5),
                                  ),
                                ),
                                child: Text(
                                  sections[sIdx].title,
                                  style: TextStyle(
                                    color: _badgeColor(sections[sIdx].title),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              for (final item in sections[sIdx].items)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          top: 7,
                                          right: 8,
                                        ),
                                        child: Container(
                                          width: 5,
                                          height: 5,
                                          decoration: BoxDecoration(
                                            color: _badgeColor(
                                              sections[sIdx].title,
                                            ),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: Text(
                                          item,
                                          style: const TextStyle(
                                            color: VeloxColors.foreground,
                                            fontSize: 13.5,
                                            height: 1.45,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (downloading) ...[
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              state.statusMessage ?? s.downloadingPct(pct),
                              style: const TextStyle(
                                color: VeloxColors.accent,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            '$pct%',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: progress > 0 ? progress : null,
                          minHeight: 7,
                          backgroundColor: VeloxColors.elevated,
                          valueColor: const AlwaysStoppedAnimation(
                            VeloxColors.accent,
                          ),
                        ),
                      ),
                    ],
                    if (err != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        err,
                        style: const TextStyle(
                          color: VeloxColors.destructive,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      autofocus: true,
                      onPressed: downloading
                          ? null
                          : () {
                              HapticFeedback.mediumImpact();
                              ref
                                  .read(appUpdateProviderV144.notifier)
                                  .downloadAndInstall();
                            },
                      icon: Icon(
                        downloading
                            ? Icons.downloading_rounded
                            : Icons.download_rounded,
                        size: 20,
                      ),
                      label: Text(
                        downloading
                            ? s.downloadingPct(pct)
                            : (err != null
                                ? s.retryDownload
                                : s.downloadAndInstall),
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(s.later),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
