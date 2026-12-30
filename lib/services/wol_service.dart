import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/app_settings.dart';
import '../models/device.dart';
import '../models/wol_result.dart';
import '../utils/mac_utils.dart';
import '../utils/network_validators.dart';

class WolException implements Exception {
  const WolException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() => message;
}

class _RouterSessionRejected implements Exception {
  const _RouterSessionRejected();
}

class _RouterSession {
  const _RouterSession({
    required this.token,
    required this.expiresInSeconds,
    required this.expiresAtMilliseconds,
  });

  final String token;
  final int expiresInSeconds;
  final int expiresAtMilliseconds;

  _RouterSession refreshedAt(DateTime now) => _RouterSession(
    token: token,
    expiresInSeconds: expiresInSeconds,
    expiresAtMilliseconds: now
        .add(Duration(seconds: expiresInSeconds))
        .millisecondsSinceEpoch,
  );
}

typedef AddressLookup = Future<List<InternetAddress>> Function(
  String host, {
  InternetAddressType type,
});

typedef DatagramSocketBinder = Future<RawDatagramSocket> Function(
  dynamic host,
  int port,
);

/// Native Dart Wake-on-LAN service replicating docs/wake-pc.sh without any
/// external API, backend service, or shell process execution.
class WolService {
  WolService({
    AddressLookup? lookupAddress,
    DatagramSocketBinder? bindSocket,
    FlutterSecureStorage? secureStorage,
  }) : _lookupAddress = lookupAddress ?? InternetAddress.lookup,
       _bindSocket = bindSocket ?? RawDatagramSocket.bind,
       _secureStorage = secureStorage ?? FlutterSecureStorage();

  static const int magicPacketLength = 102;
  static const int _syncStreamLength = 6;
  static const int _macRepetitions = 16;

  final AddressLookup _lookupAddress;
  final DatagramSocketBinder _bindSocket;
  final FlutterSecureStorage _secureStorage;

  /// Builds the standard 102-byte Wake-on-LAN magic packet:
  /// 6 bytes of 0xFF followed by 16 repetitions of the 6-byte target MAC.
  Uint8List buildMagicPacket(String macAddress) {
    final macBytes = parseMacBytes(macAddress);
    final packet = Uint8List(magicPacketLength);

    for (var i = 0; i < _syncStreamLength; i++) {
      packet[i] = 0xFF;
    }

    for (var rep = 0; rep < _macRepetitions; rep++) {
      final offset = _syncStreamLength + (rep * 6);
      packet.setRange(offset, offset + 6, macBytes);
    }

    return packet;
  }

  /// Executes the full wake workflow for a [Device], using [settings] for
  /// optional router ubus port-forwarding (`WakeMode.full`) when configured.
  Future<WolTransmissionResult> wakeDevice(
    Device device, {
    required AppSettings settings,
  }) async {
    var routerApplied = false;

    // Full is an explicit per-device request to synchronize the router. Keep
    // the legacy global option effective for devices configured before modes.
    if (settings.syncArpWithWake) {
      await _applyRouterPortForwarding(
        settings,
        internal: device.internalNetwork,
      );
      routerApplied = true;
    }

    return sendMagicPacket(
      macAddress: device.macAddress,
      host: device.host,
      port: device.port,
      count: device.packetCount,
      routerPortForwardApplied: routerApplied,
    );
  }

  /// Resolves [host] and sends [count] 102-byte UDP magic packets to [port].
  Future<WolTransmissionResult> sendMagicPacket({
    required String macAddress,
    required String host,
    required int port,
    int count = 1,
    bool broadcast = true,
    bool routerPortForwardApplied = false,
  }) async {
    final Uint8List packet;
    try {
      packet = buildMagicPacket(macAddress);
    } on FormatException catch (e) {
      throw WolException(e.message, e);
    }

    final normalizedHost = normalizeHostInput(host);
    if (normalizedHost.isEmpty || !validateHost(normalizedHost)) {
      throw WolException("Invalid destination host: '$host'");
    }
    if (!validatePort(port)) {
      throw WolException("Invalid UDP port: '$port' (must be 1..65535)");
    }
    if (!validatePacketCount(count)) {
      throw WolException("Invalid packet count: '$count' (must be 1..100)");
    }

    final resolvedAddress = await _resolveDestination(normalizedHost);
    final bindAddress = resolvedAddress.type == InternetAddressType.IPv6
        ? InternetAddress.anyIPv6
        : InternetAddress.anyIPv4;

    RawDatagramSocket? socket;
    try {
      socket = await _bindSocket(bindAddress, 0);
      final shouldBroadcast =
          broadcast && resolvedAddress.type == InternetAddressType.IPv4;
      if (shouldBroadcast) {
        socket.broadcastEnabled = true;
      }

      var packetsSent = 0;
      final writeEvents = socket
          .where((e) => e == RawSocketEvent.write)
          .asBroadcastStream();
      for (var i = 0; i < count; i++) {
        socket.writeEventsEnabled = true;
        var sentBytes = socket.send(packet, resolvedAddress, port);
        if (sentBytes == 0) {
          // Wait briefly for the non-blocking socket to become writable and retry.
          try {
            await writeEvents.first.timeout(const Duration(seconds: 1));
            sentBytes = socket.send(packet, resolvedAddress, port);
          } on TimeoutException {
            // Fall through to check sentBytes below.
          } on StateError {
            // Socket stream closed before write event.
          }
        }
        if (sentBytes != packet.length) {
          throw WolException(
            'UDP socket sent $sentBytes of ${packet.length} bytes to '
            '${resolvedAddress.address}:$port.',
          );
        }
        packetsSent++;
      }

      return WolTransmissionResult(
        macAddress: macAddress.trim().toUpperCase(),
        targetHost: normalizedHost,
        resolvedAddress: resolvedAddress.address,
        port: port,
        packetSizeBytes: packet.length,
        packetsAttempted: count,
        packetsSent: packetsSent,
        broadcastEnabled: shouldBroadcast,
        routerPortForwardApplied: routerPortForwardApplied,
        transmittedAt: DateTime.now(),
      );
    } on SocketException catch (e) {
      throw WolException(
        'UDP transmission failed for $normalizedHost:$port (${e.message})',
        e,
      );
    } finally {
      if (socket != null) {
        try {
          socket.writeEventsEnabled = false;
        } on SocketException {
          // The socket may already have been closed by the platform.
        } on StateError {
          // Ignore a closed socket while still ensuring close() is attempted.
        }
        socket.close();
      }
    }
  }

  Future<InternetAddress> _resolveDestination(String host) async {
    final parsed = InternetAddress.tryParse(host);
    if (parsed != null) return parsed;

    try {
      final results = await _lookupAddress(
        host,
        type: InternetAddressType.any,
      ).timeout(const Duration(seconds: 8));
      if (results.isEmpty) {
        throw WolException("DNS lookup returned no addresses for '$host'");
      }
      // Prefer IPv4 when both are returned, matching typical LAN/DDNS WoL routing.
      for (final addr in results) {
        if (addr.type == InternetAddressType.IPv4) return addr;
      }
      return results.first;
    } on TimeoutException catch (e) {
      throw WolException("DNS lookup timed out for '$host'.", e);
    } on SocketException catch (e) {
      throw WolException("Failed to resolve host '$host': ${e.message}", e);
    }
  }

  /// Mirrors wake-pc.sh `router_login` + `router_apply_portfwd` via native
  /// `dart:io` HttpClient without invoking curl or a shell.
  Future<void> _applyRouterPortForwarding(
    AppSettings settings, {
    required bool internal,
  }) async {
    final routerHost = settings.routerHostFor(internal);
    final routerUser = settings.routerUserFor(internal);
    final routerPassword = settings.routerPasswordFor(internal);
    if (routerHost.trim().isEmpty ||
        routerUser.trim().isEmpty ||
        routerPassword.isEmpty) {
      throw const WolException(
        'Full mode requires router host, username, and password in Settings.',
      );
    }
    if (!isValidRouterUrl(routerHost)) {
      throw WolException(
        "Invalid router URL: '$routerHost' (expected http:// or https://)",
      );
    }

    final configuredUrl = routerHost.trim().replaceAll(RegExp(r'/+$'), '');
    final ubusUrl = configuredUrl.endsWith('/ubus')
        ? configuredUrl
        : '$configuredUrl/ubus';
    final ubusUri = Uri.parse(ubusUrl);
    final timeout = Duration(
      seconds: settings.requestTimeoutSeconds.clamp(1, 60),
    );

    final client = HttpClient()..connectionTimeout = timeout;
    if (settings.routerInsecureTls) {
      client.badCertificateCallback = (_, _, _) => true;
    }

    try {
      final username = routerUser.trim();
      final sessionKey = _routerSessionKey(ubusUri, username);
      var session = await _readRouterSession(sessionKey);
      if (session != null) {
        try {
          await _routerApplyPortfwd(
            client: client,
            ubusUri: ubusUri,
            referer: configuredUrl,
            token: session.token,
            timeout: timeout,
          );
          await _saveRouterSession(
            sessionKey,
            session.refreshedAt(DateTime.now()),
          );
          return;
        } on WolException catch (error) {
          if (error.cause is! _RouterSessionRejected) rethrow;
          await _deleteRouterSession(sessionKey);
        }
      }

      session = await _routerLogin(
        client: client,
        ubusUri: ubusUri,
        referer: configuredUrl,
        username: username,
        password: routerPassword,
        timeout: timeout,
      );
      await _routerApplyPortfwd(
        client: client,
        ubusUri: ubusUri,
        referer: configuredUrl,
        token: session.token,
        timeout: timeout,
      );
      await _saveRouterSession(sessionKey, session.refreshedAt(DateTime.now()));
    } finally {
      client.close(force: true);
    }
  }

  Future<_RouterSession> _routerLogin({
    required HttpClient client,
    required Uri ubusUri,
    required String referer,
    required String username,
    required String password,
    required Duration timeout,
  }) async {
    final payload = {
      'jsonrpc': '2.0',
      'id': _rpcId(),
      'method': 'call',
      'params': [
        '00000000000000000000000000000000',
        'session',
        'login',
        {'username': username, 'password': password},
      ],
    };

    final json = await _ubusPost(
      client: client,
      uri: ubusUri,
      referer: referer,
      payload: payload,
      timeout: timeout,
    );

    final status = _parseRpcStatus(json);
    if (status != 0) {
      throw WolException(
        "Router login failed (ubus status: '${status ?? 'unknown'}').",
      );
    }

    final result = json['result'];
    if (result is List && result.length > 1 && result[1] is Map) {
      final sessionData = result[1] as Map;
      final token = sessionData['ubus_rpc_session']?.toString();
      if (token != null && token.isNotEmpty && token != 'null') {
        final timeoutSeconds = _positiveInt(sessionData['timeout']);
        final remainingSeconds = _positiveInt(sessionData['expires']);
        final expiresInSeconds = timeoutSeconds ?? remainingSeconds ?? 300;
        final remaining =
            remainingSeconds != null && remainingSeconds < expiresInSeconds
            ? remainingSeconds
            : expiresInSeconds;
        return _RouterSession(
          token: token,
          expiresInSeconds: expiresInSeconds,
          expiresAtMilliseconds: DateTime.now()
              .add(Duration(seconds: remaining))
              .millisecondsSinceEpoch,
        );
      }
    }

    throw const WolException(
      'Router login succeeded but ubus_rpc_session token was missing.',
    );
  }

  Future<void> _routerApplyPortfwd({
    required HttpClient client,
    required Uri ubusUri,
    required String referer,
    required String token,
    required Duration timeout,
  }) async {
    final payload = {
      'jsonrpc': '2.0',
      'id': _rpcId(),
      'method': 'call',
      'params': [
        token,
        'data_repo.weboui',
        'portfwd_set',
        {'redirect': <dynamic>[]},
      ],
    };

    final json = await _ubusPost(
      client: client,
      uri: ubusUri,
      referer: referer,
      payload: payload,
      timeout: timeout,
    );

    if (_isRouterSessionRejected(json)) {
      throw WolException(
        'The router session expired or was rejected.',
        const _RouterSessionRejected(),
      );
    }

    final status = _parseRpcStatus(json);
    if (status != 0) {
      throw WolException(
        "Port-forwarding RPC failed (ubus status: '${status ?? 'unknown'}').",
      );
    }

    final result = json['result'];
    final pfStatus = (result is List && result.length > 1 && result[1] is Map)
        ? result[1]['status']
        : null;
    if (pfStatus != true) {
      throw WolException(
        "Port-forwarding failed (status is '${pfStatus ?? 'missing'}', expected true).",
      );
    }
  }

  Future<Map<String, dynamic>> _ubusPost({
    required HttpClient client,
    required Uri uri,
    required String referer,
    required Map<String, dynamic> payload,
    required Duration timeout,
  }) async {
    try {
      final request = await client.postUrl(uri).timeout(timeout);
      request.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      request.headers.set('Referer', referer);
      request.write(jsonEncode(payload));

      final response = await request.close().timeout(timeout);
      final body = await _readLimitedBody(response, 16 * 1024).timeout(timeout);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw WolException(
          'Router HTTP ${response.statusCode} from $uri: $body',
        );
      }

      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        throw const WolException('Router returned unexpected JSON response.');
      }
      return decoded;
    } on TimeoutException catch (e) {
      throw WolException('Router request timed out ($uri).', e);
    } on SocketException catch (e) {
      throw WolException('Router connection failed (${e.message}).', e);
    } on FormatException catch (e) {
      throw WolException('Router returned invalid JSON.', e);
    }
  }

  Future<String> _readLimitedBody(
    HttpClientResponse response,
    int limit,
  ) async {
    final bytes = <int>[];
    await for (final chunk in response) {
      final remaining = limit - bytes.length;
      if (remaining <= 0) break;
      bytes.addAll(chunk.take(remaining));
    }
    return utf8.decode(bytes, allowMalformed: true);
  }

  int? _parseRpcStatus(Map<String, dynamic> json) {
    final result = json['result'];
    if (result is List && result.isNotEmpty) {
      final raw = result.first;
      if (raw is int) return raw;
      return int.tryParse(raw?.toString() ?? '');
    }
    return null;
  }

  bool _isRouterSessionRejected(Map<String, dynamic> json) {
    final error = json['error'];
    if (error is Map) {
      final code = int.tryParse(error['code']?.toString() ?? '');
      final message = error['message']?.toString().toLowerCase() ?? '';
      if (code == -32002 || message.contains('access denied')) return true;
    }
    // UBUS_STATUS_PERMISSION_DENIED.
    return _parseRpcStatus(json) == 6;
  }

  int? _positiveInt(Object? value) {
    final parsed = value is int ? value : int.tryParse(value?.toString() ?? '');
    return parsed != null && parsed > 0 ? parsed : null;
  }

  String _routerSessionKey(Uri ubusUri, String username) {
    final identity = '${ubusUri.toString()}\n$username';
    final encoded = base64Url.encode(utf8.encode(identity)).replaceAll('=', '');
    return 'openwrt_session_$encoded';
  }

  Future<_RouterSession?> _readRouterSession(String key) async {
    try {
      final raw = await _secureStorage.read(key: key);
      if (raw == null) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        await _deleteRouterSession(key);
        return null;
      }
      final token = decoded['token']?.toString() ?? '';
      final expiresInSeconds = _positiveInt(decoded['expiresInSeconds']);
      final expiresAtMilliseconds = _positiveInt(
        decoded['expiresAtMilliseconds'],
      );
      if (token.isEmpty ||
          expiresInSeconds == null ||
          expiresAtMilliseconds == null ||
          expiresAtMilliseconds <=
              DateTime.now().millisecondsSinceEpoch + 5000) {
        await _deleteRouterSession(key);
        return null;
      }
      return _RouterSession(
        token: token,
        expiresInSeconds: expiresInSeconds,
        expiresAtMilliseconds: expiresAtMilliseconds,
      );
    } on Object {
      // If secure storage is unavailable, preserve the original login flow.
      return null;
    }
  }

  Future<void> _saveRouterSession(String key, _RouterSession session) async {
    try {
      await _secureStorage.write(
        key: key,
        value: jsonEncode({
          'token': session.token,
          'expiresInSeconds': session.expiresInSeconds,
          'expiresAtMilliseconds': session.expiresAtMilliseconds,
        }),
      );
    } on Object {
      // Token persistence is best effort; router actions still succeed.
    }
  }

  Future<void> _deleteRouterSession(String key) async {
    try {
      await _secureStorage.delete(key: key);
    } on Object {
      // Ignore secure-storage cleanup failures and let the login retry proceed.
    }
  }

  String _rpcId() => DateTime.now().millisecondsSinceEpoch.toString();
}
