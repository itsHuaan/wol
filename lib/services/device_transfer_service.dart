import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/device.dart';
import '../repositories/device_repository.dart';
import '../utils/mac_utils.dart';
import '../utils/network_validators.dart';

/// Imports and exports saved devices as JSON through Android's document picker.
class DeviceTransferService {
  DeviceTransferService({MethodChannel? channel})
    : _channel = channel ?? _defaultChannel;

  static const MethodChannel _defaultChannel = MethodChannel(
    'com.itshuaan.wol/storage',
  );

  final MethodChannel _channel;

  Future<bool> exportDevices(List<Device> devices) async {
    final json = const JsonEncoder.withIndent('  ')
        .convert(devices.map((device) => device.toJson()).toList());
    return await _channel.invokeMethod<bool>('exportDevices', {'json': json}) ??
        false;
  }

  /// Returns null when the user cancels the file picker.
  Future<List<Device>?> importDevices() async {
    final json = await _channel.invokeMethod<String?>('importDevices');
    if (json == null) return null;
    return decodeDevices(json);
  }

  /// Accepts this app's exported device list, plus a `{ "devices": [...] }`
  /// wrapper for files that add their own metadata.
  static List<Device> decodeDevices(String json) {
    final decoded = jsonDecode(json);
    final rawDevices = decoded is List
        ? decoded
        : decoded is Map<String, dynamic>
        ? decoded['devices']
        : null;
    if (rawDevices is! List) {
      throw const FormatException('The file must contain a JSON device list.');
    }

    final devices = <Device>[];
    final ids = <String>{};
    for (var index = 0; index < rawDevices.length; index++) {
      final raw = rawDevices[index];
      if (raw is! Map<String, dynamic>) {
        throw FormatException('Device ${index + 1} is not a JSON object.');
      }

      final rawPort = _optionalInt(raw['port']);
      if (raw['port'] != null && !validatePort(rawPort)) {
        throw FormatException(
          'Device ${index + 1} has an invalid destination port.',
        );
      }
      final rawPacketCount = _optionalInt(raw['packetCount']);
      if (raw['packetCount'] != null && !validatePacketCount(rawPacketCount)) {
        throw FormatException(
          'Device ${index + 1} has an invalid packet count.',
        );
      }
      final rawInternalPort = _optionalInt(raw['internalPort']);
      if (raw['internalPort'] != null && !validatePort(rawInternalPort)) {
        throw FormatException(
          'Device ${index + 1} has an invalid internal port.',
        );
      }
      if (raw.containsKey('internalNetwork') &&
          raw['internalNetwork'] is! bool) {
        throw FormatException(
          'Device ${index + 1} has an invalid LAN/WAN mode.',
        );
      }

      final device = Device.fromJson(raw);
      final id = device.id.trim();
      final name = device.name.trim();
      final macAddress = device.macAddress.trim();
      if (id.isEmpty || name.isEmpty) {
        throw FormatException('Device ${index + 1} needs an ID and name.');
      }
      if (!ids.add(id)) {
        throw FormatException('The file contains duplicate device ID "$id".');
      }
      if (!validateMac(macAddress)) {
        throw FormatException('"$name" has an invalid MAC address.');
      }
      if (!validateHost(device.host)) {
        throw FormatException('"$name" has an invalid destination host.');
      }
      if (!validatePort(device.port)) {
        throw FormatException('"$name" has an invalid destination port.');
      }
      if (!validatePacketCount(device.packetCount)) {
        throw FormatException('"$name" has an invalid packet count.');
      }
      if (device.internalPort != null && !validatePort(device.internalPort)) {
        throw FormatException('"$name" has an invalid internal port.');
      }

      devices.add(
        device.copyWith(
          id: id,
          name: name,
          macAddress: macAddress.toUpperCase(),
          host: device.host.trim(),
        ),
      );
    }
    return devices;
  }

  static int? _optionalInt(Object? value) {
    if (value is int) return value;
    if (value == null) return null;
    return int.tryParse(value.toString());
  }

  static Future<void> applyDevices({
    required DeviceRepository repository,
    required List<Device> imported,
    required bool replace,
  }) async {
    if (replace) {
      await repository.saveDevices(imported);
      return;
    }

    final merged = <String, Device>{
      for (final device in await repository.loadDevices()) device.id: device,
    };
    for (final device in imported) {
      merged[device.id] = device;
    }
    await repository.saveDevices(merged.values.toList());
  }
}
