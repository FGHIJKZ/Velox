import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v3.dart';
import '../../core/services/update_checker_v3.dart';
import 'glass_components_v3.dart';

class UpdateDialogV3 extends ConsumerWidget {
  const UpdateDialogV3({super.key, required this.update});

  final AppUpdateInfoV3 update;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appUpdateProviderV3);
    final downloading = state.downloading;
    final progress = state.progress.clamp(0.0, 1.0);
    final pct = (progress * 100).round();
    final err = state.error;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: GlassBox(
          borderRadius: 24,
          color: const Color(0xE611131C),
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
                            boxShadow: [
                              BoxShadow(
                                color: VeloxColors.accent.withValues(alpha: 0.4),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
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
                                        'v${UpdateCheckerV3.currentVersionName} → v${update.versionName}',
                                    textColor: VeloxColors.mutedForeground,
                                  ),
                                  const PillTag(
                                    label: 'มีเวอร์ชันใหม่',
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
                      constraints: const BoxConstraints(maxHeight: 180),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: VeloxColors.background.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white10),
                      ),
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'สิ่งใหม่ในเวอร์ชันนี้',
                              style: TextStyle(
                                color: VeloxColors.mutedForeground,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              update.notes.isNotEmpty
                                  ? update.notes
                                  : 'ปรับปรุงหน้าตาและประสิทธิภาพโดยรวม',
                              style: const TextStyle(
                                color: VeloxColors.foreground,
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
                                  .read(appUpdateProviderV3.notifier)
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
