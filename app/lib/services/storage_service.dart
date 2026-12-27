import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const _kToken = 'auth_token';
  static const _kLang = 'app_language';
  static const _kLargeText = 'large_text';
  static const _kVehicle = 'compare_vehicle';
  static const _kApiUrl = 'api_base_url';

  Future<String?> getToken() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_kToken);
  }

  Future<void> setToken(String? token) async {
    final p = await SharedPreferences.getInstance();
    if (token == null || token.isEmpty) {
      await p.remove(_kToken);
    } else {
      await p.setString(_kToken, token);
    }
  }

  Future<String> getLanguage() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_kLang) ?? 'en';
  }

  Future<void> setLanguage(String lang) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kLang, lang);
  }

  Future<bool> getLargeText() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(_kLargeText) ?? false;
  }

  Future<void> setLargeText(bool enabled) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kLargeText, enabled);
  }

  Future<String> getVehicleType() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_kVehicle) ?? 'car_petrol';
  }

  Future<void> setVehicleType(String vehicle) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kVehicle, vehicle);
  }

  Future<String?> getApiUrl() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_kApiUrl);
  }

  Future<void> setApiUrl(String url) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kApiUrl, url.trim());
  }
}
