import '../models/app_settings.dart';
import 'local_storage.dart';

class SettingsRepository {
  SettingsRepository({LocalStorage? storage})
    : _storage = storage ?? FileLocalStorage();

  static const String _storageKey = 'settings';
  static const String _routerSectionExpandedKey = 'routerSectionExpanded';

  final LocalStorage _storage;
  AppSettings? _loadedSettings;
  Future<AppSettings>? _loadFuture;
  bool _loadFailed = false;

  Future<AppSettings> loadSettings() {
    final loaded = _loadedSettings;
    if (loaded != null) return Future.value(loaded);
    return _loadFuture ??= _readSettings();
  }

  Future<AppSettings> _readSettings() async {
    try {
      final map = await _storage.readJsonMap(_storageKey);
      final loaded = map == null
          ? const AppSettings()
          : AppSettings.fromJson(map);
      _loadedSettings = loaded;
      _loadFailed = false;
      return loaded;
    } catch (_) {
      _loadFuture = null;
      _loadFailed = true;
      rethrow;
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    if (_loadFailed) {
      throw StateError(
        'Settings could not be read; refusing to overwrite them.',
      );
    }
    await loadSettings();
    await _storage.withExclusiveLock(_storageKey, () async {
      await _storage.writeJson(_storageKey, settings.toJson());
      _loadedSettings = settings;
    });
  }

  Future<AppSettings> updateSettings(
    AppSettings Function(AppSettings current) update,
  ) async {
    if (_loadFailed) {
      throw StateError(
        'Settings could not be read; refusing to overwrite them.',
      );
    }
    await loadSettings();
    return _storage.withExclusiveLock(_storageKey, () async {
      final Map<String, dynamic>? map;
      try {
        map = await _storage.readJsonMap(_storageKey);
      } catch (_) {
        _loadedSettings = null;
        _loadFuture = null;
        _loadFailed = true;
        rethrow;
      }
      final current = map == null
          ? const AppSettings()
          : AppSettings.fromJson(map);
      final updated = update(current);
      await _storage.writeJson(_storageKey, updated.toJson());
      _loadedSettings = updated;
      return updated;
    });
  }

  Future<bool> loadRouterSectionExpanded({bool fallback = false}) async {
    final stored = await _storage.readString(_routerSectionExpandedKey);
    return stored == null ? fallback : stored == 'true';
  }

  Future<void> saveRouterSectionExpanded(bool expanded) async {
    await _storage.writeString(_routerSectionExpandedKey, '$expanded');
  }
}
