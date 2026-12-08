import '../models/app_settings.dart';
import 'local_storage.dart';

class SettingsRepository {
  SettingsRepository({LocalStorage? storage})
      : _storage = storage ?? FileLocalStorage();

  static const String _storageKey = 'settings';

  final LocalStorage _storage;

  Future<AppSettings> loadSettings() async {
    final map = await _storage.readJsonMap(_storageKey);
    if (map == null) return const AppSettings();
    return AppSettings.fromJson(map);
  }

  Future<void> saveSettings(AppSettings settings) async {
    await _storage.writeJson(_storageKey, settings.toJson());
  }
}
