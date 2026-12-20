import 'package:flutter/services.dart';

class PlatformBridge {
  static const _channel = MethodChannel('com.velox.player/platform');
  static const _pipEvents = EventChannel('com.velox.player/pip');

  Stream<bool> get pipModeStream =>
      _pipEvents.receiveBroadcastStream().map((e) => e == true);

  Future<bool> isAndroidTv() async {
    try {
      return await _channel.invokeMethod<bool>('isAndroidTv') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<String> getDeviceModel() async {
    try {
      return await _channel.invokeMethod<String>('getDeviceModel') ?? 'Android';
    } catch (_) {
      return 'Android';
    }
  }

  Future<double> getBrightness() async {
    try {
      return await _channel.invokeMethod<double>('getBrightness') ?? 0.5;
    } catch (_) {
      return 0.5;
    }
  }

  Future<void> setBrightness(double value) async {
    try {
      await _channel.invokeMethod<void>('setBrightness', {
        'value': value.clamp(0.01, 1.0),
      });
    } catch (_) {}
  }

  Future<double> getVolume() async {
    try {
      return await _channel.invokeMethod<double>('getVolume') ?? 0.5;
    } catch (_) {
      return 0.5;
    }
  }

  Future<void> setVolume(double value) async {
    try {
      await _channel.invokeMethod<void>('setVolume', {
        'value': value.clamp(0.0, 1.0),
      });
    } catch (_) {}
  }

  Future<int?> getBatteryLevel() async {
    try {
      final level = await _channel.invokeMethod<int>('getBatteryLevel');
      if (level == null || level < 0 || level > 100) return null;
      return level;
    } catch (_) {
      return null;
    }
  }

  Future<bool> openExternalUrl(String url) async {
    try {
      return await _channel.invokeMethod<bool>('openExternalUrl', {
            'url': url,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openExternalVideo(String url, {String title = 'Velox'}) async {
    try {
      return await _channel.invokeMethod<bool>('openExternalVideo', {
            'url': url,
            'title': title,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> enterPip() async {
    try {
      return await _channel.invokeMethod<bool>('enterPip') ?? false;
    } catch (_) {
      return false;
    }
  }
}
