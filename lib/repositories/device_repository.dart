import '../models/device.dart';
import '../models/wake_mode.dart';
import 'local_storage.dart';

class DeviceRepository {
  DeviceRepository({LocalStorage? storage})
      : _storage = storage ?? FileLocalStorage();

  static const String _storageKey = 'devices';
  static const String _selectedDeviceStorageKey = 'selected_device_id';
  static int _idCounter = 0;

  final LocalStorage _storage;

  Future<List<Device>> loadDevices() async {
    final rawList = await _storage.readJsonList(_storageKey);
    if (rawList == null) return [];

    return rawList
        .whereType<Map<String, dynamic>>()
        .map(Device.fromJson)
        .toList();
  }

  Future<void> saveDevices(List<Device> devices) async {
    await _storage.writeJson(
      _storageKey,
      devices.map((d) => d.toJson()).toList(),
    );
  }

  Future<String?> loadSelectedDeviceId() {
    return _storage.readString(_selectedDeviceStorageKey);
  }

  Future<void> saveSelectedDeviceId(String? deviceId) async {
    if (deviceId == null) {
      await _storage.remove(_selectedDeviceStorageKey);
    } else {
      await _storage.writeString(_selectedDeviceStorageKey, deviceId);
    }
  }

  Future<Device> addDevice({
    required String name,
    required String macAddress,
    required String host,
    required int port,
    int? internalPort,
    int packetCount = 1,
    WakeMode wakeMode = WakeMode.magic,
    bool internalNetwork = false,
  }) async {
    final devices = await loadDevices();
    final now = DateTime.now();
    final created = Device(
      id: _generateId(now, devices),
      name: name.trim(),
      macAddress: macAddress.trim().toUpperCase(),
      host: host.trim().isEmpty ? '255.255.255.255' : host.trim(),
      port: port,
      internalPort: internalPort,
      packetCount: packetCount < 1 ? 1 : packetCount,
      wakeMode: wakeMode,
      internalNetwork: internalNetwork,
      createdAt: now,
      updatedAt: now,
    );
    devices.add(created);
    await saveDevices(devices);
    return created;
  }

  Future<Device> updateDevice(Device updated) async {
    final devices = await loadDevices();
    final idx = devices.indexWhere((d) => d.id == updated.id);
    if (idx == -1) {
      throw StateError('Device ${updated.id} not found');
    }
    final saved = updated.copyWith(
      name: updated.name.trim(),
      macAddress: updated.macAddress.trim().toUpperCase(),
      host: updated.host.trim().isEmpty ? '255.255.255.255' : updated.host.trim(),
      updatedAt: DateTime.now(),
    );
    devices[idx] = saved;
    await saveDevices(devices);
    return saved;
  }

  Future<void> deleteDevice(String deviceId) async {
    final devices = await loadDevices();
    devices.removeWhere((d) => d.id == deviceId);
    await saveDevices(devices);
  }

  /// Persists the most recent wake packet dispatch timestamp without altering
  /// edit metadata (`updatedAt`).
  Future<Device?> recordWake(String deviceId, {DateTime? at}) async {
    final devices = await loadDevices();
    final idx = devices.indexWhere((d) => d.id == deviceId);
    if (idx == -1) return null;
    final saved = devices[idx].copyWith(lastWokenAt: at ?? DateTime.now());
    devices[idx] = saved;
    await saveDevices(devices);
    return saved;
  }

  String _generateId(DateTime now, Iterable<Device> existing) {
    final existingIds = existing.map((d) => d.id).toSet();
    var candidate = '${now.microsecondsSinceEpoch}_${_idCounter++}';
    while (existingIds.contains(candidate)) {
      candidate = '${now.microsecondsSinceEpoch}_${_idCounter++}';
    }
    return candidate;
  }
}
