import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:wol/models/app_settings.dart';
import 'package:wol/models/device.dart';
import 'package:wol/models/wake_mode.dart';
import 'package:wol/services/wol_service.dart';

class _FakeRawDatagramSocket extends Stream<RawSocketEvent>
    implements RawDatagramSocket {
  _FakeRawDatagramSocket({
    required this.sendImpl,
  });

  final int Function(List<int> buffer, InternetAddress address, int port) sendImpl;
  bool closed = false;
  bool _broadcastEnabled = false;
  bool _writeEventsEnabled = true;
  final List<({List<int> data, InternetAddress address, int port})> sentCalls = [];
  final StreamController<RawSocketEvent> _controller =
      StreamController<RawSocketEvent>.broadcast();

  @override
  bool get broadcastEnabled => _broadcastEnabled;

  @override
  set broadcastEnabled(bool value) {
    _broadcastEnabled = value;
  }

  @override
  bool get writeEventsEnabled => _writeEventsEnabled;

  @override
  set writeEventsEnabled(bool value) {
    _writeEventsEnabled = value;
    if (value && !_controller.isClosed) {
      Future.microtask(() {
        if (!_controller.isClosed) {
          _controller.add(RawSocketEvent.write);
        }
      });
    }
  }

  @override
  StreamSubscription<RawSocketEvent> listen(
    void Function(RawSocketEvent event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return _controller.stream.listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  int send(List<int> buffer, InternetAddress address, int port) {
    sentCalls.add((data: List<int>.from(buffer), address: address, port: port));
    return sendImpl(buffer, address, port);
  }

  @override
  void close() {
    closed = true;
    _controller.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('WolService magic packet generation', () {
    test('produces exact 102-byte magic packet with 6x 0xFF and 16x MAC', () {
      final service = WolService();
      final packet = service.buildMagicPacket('D8:5E:D3:99:60:74');

      expect(packet.length, 102);
      for (var i = 0; i < 6; i++) {
        expect(packet[i], 0xFF);
      }

      final expectedMac = [0xD8, 0x5E, 0xD3, 0x99, 0x60, 0x74];
      for (var rep = 0; rep < 16; rep++) {
        final offset = 6 + rep * 6;
        expect(packet.sublist(offset, offset + 6), equals(expectedMac));
      }
    });

    test('accepts hyphenated lowercase MAC and rejects invalid MACs', () {
      final service = WolService();
      final packet = service.buildMagicPacket('aa-bb-cc-dd-ee-ff');
      expect(packet.length, 102);
      expect(
        packet.sublist(6, 12),
        equals([0xAA, 0xBB, 0xCC, 0xDD, 0xEE, 0xFF]),
      );

      expect(
        () => service.buildMagicPacket('invalid-mac'),
        throwsFormatException,
      );
    });
  });

  group('WolService UDP transmission & error handling', () {
    test('transmits exact 102-byte UDP packet(s) to configurable port on loopback',
        () async {
      final receiver = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(receiver.close);

      final received = <Uint8List>[];
      final completer = Completer<void>();

      final sub = receiver.listen((event) {
        if (event == RawSocketEvent.read) {
          final dg = receiver.receive();
          if (dg != null) {
            received.add(dg.data);
            if (received.length == 3 && !completer.isCompleted) {
              completer.complete();
            }
          }
        }
      });
      addTearDown(sub.cancel);

      final service = WolService();
      final result = await service.sendMagicPacket(
        macAddress: 'D8:5E:D3:99:60:74',
        host: '127.0.0.1',
        port: receiver.port,
        count: 3,
      );

      await completer.future.timeout(const Duration(seconds: 3));

      expect(received.length, 3);
      final expectedPacket = service.buildMagicPacket('D8:5E:D3:99:60:74');
      for (final pkt in received) {
        expect(pkt.length, 102);
        expect(pkt, equals(expectedPacket));
      }

      expect(result.packetSizeBytes, 102);
      expect(result.packetsAttempted, 3);
      expect(result.packetsSent, 3);
      expect(result.port, receiver.port);
      expect(
        result.describeTransmission(deviceName: 'Test PC'),
        contains('not independently confirmed'),
      );
    });

    test('enables broadcast, uses non-9 ports, and closes socket even on send error',
        () async {
      late _FakeRawDatagramSocket fakeSocket;
      final service = WolService(
        bindSocket: (host, port) async {
          fakeSocket = _FakeRawDatagramSocket(
            sendImpl: (buffer, address, targetPort) => buffer.length,
          );
          return fakeSocket;
        },
      );

      final result = await service.sendMagicPacket(
        macAddress: '00:11:22:33:44:55',
        host: '192.168.1.255',
        port: 55559,
        count: 2,
      );

      expect(fakeSocket.broadcastEnabled, isTrue);
      expect(fakeSocket.closed, isTrue);
      expect(fakeSocket.sentCalls.length, 2);
      expect(fakeSocket.sentCalls.first.address.address, '192.168.1.255');
      expect(fakeSocket.sentCalls.first.port, 55559);
      expect(result.broadcastEnabled, isTrue);

      // Verify socket is closed when send() fails (returns 0 bytes)
      final failingService = WolService(
        bindSocket: (host, port) async {
          fakeSocket = _FakeRawDatagramSocket(sendImpl: (_, _, _) => 0);
          return fakeSocket;
        },
      );

      await expectLater(
        failingService.sendMagicPacket(
          macAddress: '00:11:22:33:44:55',
          host: '255.255.255.255',
          port: 9,
        ),
        throwsA(isA<WolException>()),
      );
      expect(fakeSocket.closed, isTrue);
    });

    test('rejects invalid MAC, invalid host, invalid port, and invalid count',
        () async {
      final service = WolService();

      await expectLater(
        service.sendMagicPacket(
          macAddress: 'bad-mac',
          host: '127.0.0.1',
          port: 9,
        ),
        throwsA(isA<WolException>()),
      );

      await expectLater(
        service.sendMagicPacket(
          macAddress: '00:11:22:33:44:55',
          host: '',
          port: 9,
        ),
        throwsA(isA<WolException>()),
      );

      await expectLater(
        service.sendMagicPacket(
          macAddress: '00:11:22:33:44:55',
          host: '127.0.0.1',
          port: 70000,
        ),
        throwsA(isA<WolException>()),
      );

      await expectLater(
        service.sendMagicPacket(
          macAddress: '00:11:22:33:44:55',
          host: '127.0.0.1',
          port: 9,
          count: 0,
        ),
        throwsA(isA<WolException>()),
      );
    });

    test('supports full mode router ubus login + portfwd_set before UDP packet',
        () async {
      final requests = <Map<String, dynamic>>[];
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      server.listen((HttpRequest req) async {
        final body = await utf8.decoder.bind(req).join();
        final decoded = jsonDecode(body) as Map<String, dynamic>;
        requests.add(decoded);

        final params = decoded['params'] as List<dynamic>;
        final namespace = params[1];
        final proc = params[2];

        req.response.headers.contentType = ContentType.json;
        if (namespace == 'session' && proc == 'login') {
          req.response.write(
            jsonEncode({
              'jsonrpc': '2.0',
              'id': decoded['id'],
              'result': [
                0,
                {'ubus_rpc_session': 'test-token-123'},
              ],
            }),
          );
        } else if (namespace == 'data_repo.weboui' && proc == 'portfwd_set') {
          req.response.write(
            jsonEncode({
              'jsonrpc': '2.0',
              'id': decoded['id'],
              'result': [
                0,
                {'status': true},
              ],
            }),
          );
        } else {
          req.response.statusCode = 400;
        }
        await req.response.close();
      });

      final receiver = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(receiver.close);
      final packetCompleter = Completer<Uint8List>();
      final sub = receiver.listen((event) {
        if (event == RawSocketEvent.read) {
          final dg = receiver.receive();
          if (dg != null && !packetCompleter.isCompleted) {
            packetCompleter.complete(dg.data);
          }
        }
      });
      addTearDown(sub.cancel);

      final service = WolService();
      final device = Device(
        id: '1',
        name: 'Home PC',
        macAddress: 'D8:5E:D3:99:60:74',
        host: '127.0.0.1',
        port: receiver.port,
        internalPort: 9,
        packetCount: 1,
        wakeMode: WakeMode.full,
      );
      final settings = AppSettings(
        routerHost: 'http://127.0.0.1:${server.port}',
        routerUbusPath: '/ubus',
        routerUser: 'admin',
        routerPassword: 'secret',
      );

      final result = await service.wakeDevice(device, settings: settings);
      final packet = await packetCompleter.future.timeout(const Duration(seconds: 3));

      expect(requests.length, 2);
      expect(requests[0]['params'][1], 'session');
      expect(requests[0]['params'][2], 'login');
      expect(requests[1]['params'][0], 'test-token-123');
      expect(requests[1]['params'][1], 'data_repo.weboui');
      expect(requests[1]['params'][2], 'portfwd_set');
      expect(packet.length, 102);
      expect(result.routerPortForwardApplied, isTrue);
    });
  });
}
