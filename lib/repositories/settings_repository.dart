import '../models/app_settings.dart';
import 'local_storage.dart';

class SettingsRepository {
  SettingsRepository({LocalStorage? storage})
    : _storage = storage ?? FileLocalStorage();

  static const String _storageKey = 'settings';
  static const String _routerSectionExpandedKey = 'routerSectionExpanded';

  final LocalStorage _storage;

  Future<AppSettings> loadSettings() async {
    final map = await _storage.readJsonMap(_storageKey);
    if (map == null) return const AppSettings();
    return AppSettings.fromJson(map);
  }

  Future<void> saveSettings(AppSettings settings) async {
    await _storage.writeJson(_storageKey, settings.toJson());
  }

  Future<bool> loadRouterSectionExpanded({bool fallback = false}) async {
    final stored = await _storage.readString(_routerSectionExpandedKey);
    return stored == null ? fallback : stored == 'true';
  }

  Future<void> saveRouterSectionExpanded(bool expanded) async {
    await _storage.writeString(_routerSectionExpandedKey, '$expanded');
  }
}
