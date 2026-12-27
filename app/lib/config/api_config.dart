import 'package:flutter/foundation.dart';

class ApiConfig {
  /// Default backend URL:
  /// - Web / Desktop: http://localhost:5000/api
  /// - Android Emulator: http://10.0.2.2:5000/api
  /// - Real Android/iOS Phone: change in Settings to http://<YOUR-PC-IP>:5000/api
  /// Can also be overridden at build/run time with --dart-define=API_BASE_URL=...
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  static String get defaultBaseUrl {
    if (_envBaseUrl.isNotEmpty) return _envBaseUrl;
    if (kIsWeb) return 'http://localhost:5000/api';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'http://10.0.2.2:5000/api';
      default:
        return 'http://localhost:5000/api';
    }
  }

  /// OpenStreetMap tile URL template (requires active internet connection)
  static const String osmTileUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  /// Default city center (Bengaluru - Sample Data)
  static const double defaultLat = 12.9716;
  static const double defaultLng = 77.5946;
}
