import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/services/update_checker_v2.dart';

class UpdateDialogV2 extends ConsumerWidget {
  const UpdateDialogV2({
    super.key,
    required this.update,
  });

  final AppUpdateInfoV2 update;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appUpdateProviderV2);
    final downloading = state.downloading;
    final progress = state.progress.clamp(0.0, 1.0);
    final pct = (progress * 100).round();
    final err = state.error;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Container(
          decoration: BoxDecoration(
            color: KinoColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.65),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(height: 4, color: KinoColors.accent),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: KinoColors.accent,
                            borderRadius: BorderRadius.circular(12),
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
                                  color: KinoColors.foreground,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 18,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: KinoColors.elevated,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'v${UpdateCheckerV2.currentVersionName} → v${update.versionName}',
                                      style: const TextStyle(
                                        color: KinoColors.mutedForeground,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: KinoColors.accent,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text(
                                      'มีเวอร์ชันใหม่',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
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
                      constraints: const BoxConstraints(maxHeight: 180),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: KinoColors.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white10),
                      ),
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'สิ่งใหม่ในเวอร์ชันนี้',
                              style: TextStyle(
                                color: KinoColors.mutedForeground,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              update.notes.isNotEmpty
                                  ? update.notes
                                  : 'ปรับปรุงประสิทธิภาพและแก้บั๊ก',
                              style: const TextStyle(
                                color: KinoColors.foreground,
                                fontSize: 14,
                                height: 1.5,
                              ),
                            ),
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
                              state.statusMessage ?? 'กำลังดาวน์โหลดอัปเดต...',
                              style: const TextStyle(
                                color: KinoColors.accent,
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
                          backgroundColor: KinoColors.elevated,
                          valueColor:
                              const AlwaysStoppedAnimation(KinoColors.accent),
                        ),
                      ),
                    ],
                    if (err != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        err,
                        style: const TextStyle(
                          color: KinoColors.destructive,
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
                                  .read(appUpdateProviderV2.notifier)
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
                            ? 'กำลังดาวน์โหลด $pct%'
                            : (err != null
                                ? 'ลองดาวน์โหลดอีกครั้ง'
                                : 'ดาวน์โหลดและติดตั้งเลย'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('ไว้ทีหลัง'),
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
