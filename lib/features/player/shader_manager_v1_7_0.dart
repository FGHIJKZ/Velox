import 'dart:io';

import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:path_provider/path_provider.dart';

enum VeloxShaderPreset {
  off,
  fsr,
  anime4k;

  static VeloxShaderPreset fromName(String? name) {
    return VeloxShaderPreset.values.firstWhere(
      (e) => e.name == name,
      orElse: () => VeloxShaderPreset.off,
    );
  }

  String label({required bool isThai}) {
    switch (this) {
      case VeloxShaderPreset.off:
        return isThai ? 'ปิด (เดิม)' : 'Off';
      case VeloxShaderPreset.fsr:
        return isThai ? 'AMD FSR (หนัง/ซีรีส์คมชัด)' : 'AMD FSR (Movies & TV)';
      case VeloxShaderPreset.anime4k:
        return isThai ? 'Anime4K CNN (อนิเมะ 4K)' : 'Anime4K CNN (Anime)';
    }
  }
}

/// Extracts bundled MIT-licensed GLSL upscaling shaders into a local cache
/// folder and applies them to `libmpv` via `glsl-shaders`.
class VeloxShaderManagerV170 {
  static const _fsrAsset = 'assets/shaders/FSR.glsl';
  static const _a4kRestoreAsset = 'assets/shaders/Anime4K_Restore_CNN_M.glsl';
  static const _a4kUpscaleAsset =
      'assets/shaders/Anime4K_Upscale_CNN_x2_M.glsl';

  static Future<String> _materializeAsset(String assetPath) async {
    final cacheDir = await getTemporaryDirectory();
    final shaderDir = Directory('${cacheDir.path}/velox_shaders');
    if (!await shaderDir.exists()) {
      await shaderDir.create(recursive: true);
    }
    final fileName = assetPath.split('/').last;
    final outFile = File('${shaderDir.path}/$fileName');
    if (!await outFile.exists() || (await outFile.length()) == 0) {
      final data = await rootBundle.load(assetPath);
      await outFile.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
    }
    return outFile.path;
  }

  static Future<void> applyPreset(
    NativePlayer platform,
    VeloxShaderPreset preset,
  ) async {
    try {
      if (preset == VeloxShaderPreset.off) {
        await platform.setProperty('glsl-shaders', '');
        return;
      }
      final sep = Platform.isWindows ? ';' : ':';
      if (preset == VeloxShaderPreset.fsr) {
        final fsr = await _materializeAsset(_fsrAsset);
        await platform.setProperty('glsl-shaders', fsr);
      } else if (preset == VeloxShaderPreset.anime4k) {
        final restore = await _materializeAsset(_a4kRestoreAsset);
        final upscale = await _materializeAsset(_a4kUpscaleAsset);
        await platform.setProperty('glsl-shaders', '$restore$sep$upscale');
      }
    } catch (_) {}
  }
}
