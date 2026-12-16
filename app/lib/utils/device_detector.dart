import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

class DeviceDetector {
  static const MethodChannel _channel = MethodChannel('masjid_alfalah/device');
  static bool _nativeIsTv = false;

  /// Inisialisasi deteksi perangkat TV dari sisi native Android (UiModeManager / Leanback)
  static Future<void> init() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final res = await _channel.invokeMethod<bool>('isTelevision');
        _nativeIsTv = res ?? false;
      } catch (_) {
        _nativeIsTv = false;
      }
    }
  }

  /// Deteksi otomatis apakah perangkat ini adalah Smart TV / Android TV / Layar Landscape TV
  static bool isTvDevice(BuildContext context) {
    // 1. Jika OS Android mendeteksi ini adalah perangkat TV (UI_MODE_TYPE_TELEVISION / Leanback)
    if (_nativeIsTv) {
      return true;
    }

    final mediaQuery = MediaQuery.of(context);
    final size = mediaQuery.size;

    // 2. Android TV / Google TV dengan navigasi D-Pad
    if (mediaQuery.navigationMode == NavigationMode.directional) {
      return true;
    }

    // 3. Layar TV / Monitor Landscape (Lebar > Tinggi dengan rasio >= 1.2, mencakup TV 720p, 1080p, 4K)
    final aspectRatio = size.height > 0 ? (size.width / size.height) : 1.0;
    if (size.width > size.height && aspectRatio >= 1.2) {
      return true;
    }

    return false;
  }

  /// Mengatur orientasi layar dan Fullscreen Immersive Mode secara otomatis sesuai perangkat
  static Future<void> applyDeviceSystemUi(bool isTv) async {
    if (isTv) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);
      await SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: [SystemUiOverlay.top, SystemUiOverlay.bottom],
      );
    }
  }
}
