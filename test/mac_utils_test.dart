import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wol/utils/mac_utils.dart';
import 'package:wol/utils/network_validators.dart';

void main() {
  group('MAC validation & formatting', () {
    test('accepts colon and hyphen separated MAC addresses', () {
      expect(validateMac('D8:5E:D3:99:60:74'), isTrue);
      expect(validateMac('d8-5e-d3-99-60-74'), isTrue);
      expect(validateMac('00:11:22:33:44:55'), isTrue);
    });

    test('rejects invalid MAC addresses', () {
      expect(validateMac(''), isFalse);
      expect(validateMac('D8:5E:D3:99:60'), isFalse);
      expect(validateMac('D8:5E:D3:99:60:7Z'), isFalse);
      expect(validateMac('D85ED3996074'), isFalse);
      expect(validateMac('D8:5E:D3:99:60:74:00'), isFalse);
    });

    test('parseMacBytes returns 6 exact bytes or throws FormatException', () {
      expect(
        parseMacBytes('D8:5E:D3:99:60:74'),
        equals(Uint8List.fromList([0xD8, 0x5E, 0xD3, 0x99, 0x60, 0x74])),
      );
      expect(
        parseMacBytes('aa-bb-cc-dd-ee-ff'),
        equals(Uint8List.fromList([0xAA, 0xBB, 0xCC, 0xDD, 0xEE, 0xFF])),
      );
      expect(() => parseMacBytes('not-a-mac'), throwsFormatException);
    });

    test('formatMacAddress formats hex input and limits to 17 chars', () {
      expect(formatMacAddress('d85ed3996074'), 'D8:5E:D3:99:60:74');
      expect(formatMacAddress('d85ed3996074abcd'), 'D8:5E:D3:99:60:74');
      expect(formatMacAddress('00-11-22'), '00:11:22');
      expect(formatMacAddress('zzz'), '');
    });

    test('MacAddressInputFormatter preserves caret position', () {
      final formatter = MacAddressInputFormatter();
      final result = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(
          text: 'd85ed3',
          selection: TextSelection.collapsed(offset: 6),
        ),
      );
      expect(result.text, 'D8:5E:D3');
      expect(result.selection.baseOffset, 8);
    });
  });

  group('Network validators', () {
    test('normalizeHostInput strips scheme and path', () {
      expect(normalizeHostInput('https://itshuaan.ddns.net/ubus'), 'itshuaan.ddns.net');
      expect(normalizeHostInput('  192.168.1.255  '), '192.168.1.255');
    });

    test('validateHost, validatePort, validatePacketCount', () {
      expect(validateHost('255.255.255.255'), isTrue);
      expect(validateHost('192.168.1.255'), isTrue);
      expect(validateHost('itshuaan.ddns.net'), isTrue);
      expect(validateHost('::1'), isTrue);
      expect(validateHost(''), isFalse);
      expect(validateHost('bad host!'), isFalse);

      expect(validatePort(9), isTrue);
      expect(validatePort(55559), isTrue);
      expect(validatePort(0), isFalse);
      expect(validatePort(65536), isFalse);

      expect(validatePacketCount(1), isTrue);
      expect(validatePacketCount(5), isTrue);
      expect(validatePacketCount(0), isFalse);
      expect(validatePacketCount(101), isFalse);
    });

    test('isBroadcastHost and subnetBroadcastForIp classify targets', () {
      expect(isBroadcastHost('255.255.255.255'), isTrue);
      expect(isBroadcastHost('192.168.1.255'), isTrue);
      expect(isBroadcastHost('192.168.1.50'), isFalse);
      expect(isBroadcastHost('myhome.ddns.net'), isFalse);

      expect(subnetBroadcastForIp('192.168.1.50'), '192.168.1.255');
      expect(subnetBroadcastForIp('10.0.4.12'), '10.0.4.255');
      expect(subnetBroadcastForIp('::1'), isNull);
      expect(subnetBroadcastForIp('not-an-ip'), isNull);
    });
  });
}
