import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// Lightweight JSON persistence abstraction backed by `dart:io` files on
/// device/desktop (with zero external package dependencies) and optional
/// in-memory storage for tests.
abstract class LocalStorage {
  final Map<String, Future<void>> _pendingLocks = {};

  Future<String?> readString(String key);
  Future<void> writeString(String key, String value);
  Future<void> remove(String key);

  Future<T> withExclusiveLock<T>(
    String key,
    Future<T> Function() action,
  ) async {
    final previous = _pendingLocks[key] ?? Future<void>.value();
    final release = Completer<void>();
    final next = release.future;
    _pendingLocks[key] = next;
    await previous;
    try {
      return await action();
    } finally {
      if (identical(_pendingLocks[key], next)) _pendingLocks.remove(key);
      release.complete();
    }
  }

  Future<Map<String, dynamic>?> readJsonMap(String key) async {
    final raw = await readString(key);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      throw const FormatException('Stored JSON value is not an object.');
    } on FormatException catch (error) {
      throw FormatException(
        'Stored JSON for "$key" is invalid: ${error.message}',
      );
    }
  }

  Future<List<dynamic>?> readJsonList(String key) async {
    final raw = await readString(key);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List<dynamic>) return decoded;
      throw const FormatException('Stored JSON value is not an array.');
    } on FormatException catch (error) {
      throw FormatException(
        'Stored JSON for "$key" is invalid: ${error.message}',
      );
    }
  }

  Future<void> writeJson(String key, Object value) {
    return writeString(key, jsonEncode(value));
  }
}

class FileLocalStorage extends LocalStorage {
  FileLocalStorage({Directory? directory}) : _explicitDirectory = directory;

  static const MethodChannel _androidStorageChannel = MethodChannel(
    'com.itshuaan.wol/storage',
  );

  final Directory? _explicitDirectory;
  Directory? _cachedDirectory;

  @override
  Future<T> withExclusiveLock<T>(String key, Future<T> Function() action) {
    return super.withExclusiveLock(key, () async {
      final dataFile = await _fileForKey(key);
      final lockFile = File('${dataFile.path}.lock');
      final handle = await lockFile.open(mode: FileMode.append);
      var locked = false;
      try {
        await handle.lock(FileLock.exclusive);
        locked = true;
        return await action();
      } finally {
        if (locked) await handle.unlock();
        await handle.close();
      }
    });
  }

  Future<Directory> _resolveDirectory() async {
    if (_cachedDirectory != null) return _cachedDirectory!;
    if (_explicitDirectory != null) {
      await _explicitDirectory.create(recursive: true);
      _cachedDirectory = _explicitDirectory;
      return _cachedDirectory!;
    }

    Directory? target;
    if (Platform.isAndroid) {
      try {
        final path = await _androidStorageChannel.invokeMethod<String>(
          'getFilesDir',
        );
        if (path != null && path.isNotEmpty) {
          target = Directory('$path/wol_data');
        }
      } on MissingPluginException {
        // Fallback when running under unit/widget tests.
      } on PlatformException {
        // Fallback below.
      }
    }

    if (target == null) {
      final base =
          Platform.environment['APPDATA'] ??
          Platform.environment['XDG_DATA_HOME'] ??
          Platform.environment['HOME'];
      if (base != null && base.isNotEmpty) {
        target = Directory('$base${Platform.pathSeparator}wol_client');
      } else {
        target = Directory(
          '${Directory.systemTemp.path}${Platform.pathSeparator}wol_client',
        );
      }
    }

    await target.create(recursive: true);
    _cachedDirectory = target;
    return target;
  }

  Future<File> _fileForKey(String key) async {
    final dir = await _resolveDirectory();
    final safeKey = key.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');
    return File('${dir.path}${Platform.pathSeparator}$safeKey.json');
  }

  @override
  Future<String?> readString(String key) async {
    final file = await _fileForKey(key);
    if (!await file.exists()) return null;
    return file.readAsString();
  }

  @override
  Future<void> writeString(String key, String value) async {
    final file = await _fileForKey(key);
    final temporary = File(
      '${file.path}.$pid.${DateTime.now().microsecondsSinceEpoch}.tmp',
    );
    try {
      await temporary.writeAsString(value, flush: true);
      await temporary.rename(file.path);
      if (Platform.isAndroid && key == 'devices') {
        try {
          await _androidStorageChannel.invokeMethod<void>(
            'refreshDeviceWidgets',
          );
        } on MissingPluginException {
          // Widget support is available only in the Android application.
        } on PlatformException {
          // Keep successful device saves independent from launcher updates.
        }
      }
    } catch (_) {
      try {
        if (await temporary.exists()) await temporary.delete();
      } on FileSystemException {
        // Preserve the original write/rename error.
      }
      rethrow;
    }
  }

  @override
  Future<void> remove(String key) async {
    try {
      final file = await _fileForKey(key);
      if (await file.exists()) {
        await file.delete();
      }
    } on FileSystemException {
      // Ignore missing/locked files on cleanup.
    }
  }
}

class MemoryLocalStorage extends LocalStorage {
  final Map<String, String> _store = {};

  @override
  Future<String?> readString(String key) async => _store[key];

  @override
  Future<void> writeString(String key, String value) async {
    _store[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    _store.remove(key);
  }
}
