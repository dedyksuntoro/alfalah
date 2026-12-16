import 'package:material_ui/material_ui.dart';
import 'services/api_service.dart';
import 'utils/device_detector.dart';
import 'utils/app_theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/mobile/mobile_home_screen.dart';
import 'screens/tv/tv_display_screen.dart';
import 'screens/tv/tv_pairing_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DeviceDetector.init();
  await ApiService.init();
  runApp(const MasjidAlFalahApp());
}

class MasjidAlFalahApp extends StatefulWidget {
  const MasjidAlFalahApp({super.key});

  @override
  State<MasjidAlFalahApp> createState() => _MasjidAlFalahAppState();
}

class _MasjidAlFalahAppState extends State<MasjidAlFalahApp> {
  bool? _lastAppliedTvUi;

  void _refreshAuth() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Masjid Al-Falah - Pengurus & TV',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      builder: (context, child) {
        final isTv = DeviceDetector.isTvDevice(context);
        return isTv
            ? (child ?? const SizedBox())
            : SafeArea(
                top: false,
                bottom: true,
                child: child ?? const SizedBox(),
              );
      },
      home: Builder(
        builder: (ctx) {
          final bool isTv = DeviceDetector.isTvDevice(ctx);

          if (_lastAppliedTvUi != isTv) {
            _lastAppliedTvUi = isTv;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              DeviceDetector.applyDeviceSystemUi(isTv);
            });
          }

          // Jika berjalan di perangkat TV Masjid:
          // Jika belum terhubung (pairing) dan belum ada token login pengurus -> tampilkan Layar Pairing TV
          if (isTv) {
            if (!ApiService.isTvPaired && !ApiService.isLoggedIn) {
              return TvPairingScreen(
                onPaired: _refreshAuth,
              );
            }
            return const TvDisplayScreen();
          }

          // Jika berjalan di HP Pengurus -> Wajib Login JWT sebagai pintu masuk awal
          if (!ApiService.isLoggedIn) {
            return LoginScreen(
              onLoginSuccess: _refreshAuth,
            );
          }

          return MobileHomeScreen(
            onLogout: _refreshAuth,
          );
        },
      ),
    );
  }
}
