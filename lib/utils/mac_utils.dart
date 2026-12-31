import 'package:flutter/services.dart';

/// Matches both the ReactJS MAC_REGEX and wake-pc.sh validate_mac regex.
final RegExp macAddressRegex = RegExp(
  r'^([0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}$',
);
final RegExp _completeMacInText = RegExp(
  r'(?<![0-9A-Fa-f])(?:[0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}(?![0-9A-Fa-f])',
);

bool validateMac(String mac) {
  return macAddressRegex.hasMatch(mac.trim());
}

/// Strips separators (`:` and `-`) and normalizes to uppercase 12-char hex.
String cleanMacHex(String mac) {
  return mac.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '').toUpperCase();
}

/// Validates [mac] and converts it to its 6 raw byte values.
Uint8List parseMacBytes(String mac) {
  final trimmed = mac.trim();
  if (!validateMac(trimmed)) {
    throw FormatException(
      "Invalid MAC address format: '$mac' (expected XX:XX:XX:XX:XX:XX or XX-XX-XX-XX-XX-XX)",
    );
  }
  final hex = cleanMacHex(trimmed);
  final bytes = Uint8List(6);
  for (var i = 0; i < 6; i++) {
    bytes[i] = int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
  }
  return bytes;
}

/// Replicates formatMacAddress from docs/wol-client/src/utils/validators.js.
String formatMacAddress(String value) {
  if (value.isEmpty) return '';
  final completeMatch = _completeMacInText.firstMatch(value);
  final input = completeMatch?.group(0) ?? value;
  final clean = input.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '').toUpperCase();
  if (clean.isEmpty) return '';
  final buffer = StringBuffer();
  final limit = clean.length > 12 ? 12 : clean.length;
  for (var i = 0; i < limit; i++) {
    if (i > 0 && i.isEven) {
      buffer.write(':');
    }
    buffer.write(clean[i]);
  }
  final formatted = buffer.toString();
  return formatted.length > 17 ? formatted.substring(0, 17) : formatted;
}

int countHexChars(String value) {
  return value.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '').length;
}

/// Replicates caretPositionForHexCount from validators.js.
int caretPositionForHexCount(int hexCount) {
  if (hexCount <= 0) return 0;
  final fullPairsBefore = ((hexCount - 1) ~/ 2) + 1;
  final colonsBefore = (fullPairsBefore - 1).clamp(0, 5);
  final pos = hexCount + colonsBefore;
  return pos > 17 ? 17 : pos;
}

/// Formats MAC input as XX:XX:XX:XX:XX:XX while preserving cursor position.
class MacAddressInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final selectionEnd = newValue.selection.extentOffset.clamp(
      0,
      newValue.text.length,
    );
    final hexBefore = countHexChars(newValue.text.substring(0, selectionEnd));
    final formatted = formatMacAddress(newValue.text);
    final caret = caretPositionForHexCount(hexBefore)
        .clamp(0, formatted.length);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: caret),
    );
  }
}
