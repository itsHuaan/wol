import 'dart:io';

/// Mirrors wake-pc.sh lines 280-281: strips optional scheme:// and trailing /path.
String normalizeHostInput(String rawHost) {
  var host = rawHost.trim();
  final schemeIdx = host.indexOf('://');
  if (schemeIdx != -1) {
    host = host.substring(schemeIdx + 3);
  }
  final slashIdx = host.indexOf('/');
  if (slashIdx != -1) {
    host = host.substring(0, slashIdx);
  }
  return host.trim();
}

bool validateHost(String rawHost) {
  final host = normalizeHostInput(rawHost);
  if (host.isEmpty) return false;
  final parsedAddress = InternetAddress.tryParse(host);
  if (parsedAddress != null) return true;
  if (RegExp(r'^\d+(?:\.\d+){3}$').hasMatch(host)) return false;
  // Valid DNS hostname / DDNS label syntax without whitespace or control chars.
  final hostnameRegex = RegExp(
    r'^(?=.{1,253}$)[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)*\.?$',
  );
  return hostnameRegex.hasMatch(host);
}

bool hostInputIncludesPort(String rawHost) {
  final host = normalizeHostInput(rawHost);
  if (InternetAddress.tryParse(host) != null) return false;
  return RegExp(r'^[^:]+:\d+$').hasMatch(host) ||
      RegExp(r'^\[[0-9A-Fa-f:.%]+\]:\d+$').hasMatch(host);
}

bool validatePort(int? port) {
  return port != null && port >= 1 && port <= 65535;
}

bool validatePacketCount(int? count) {
  return count != null && count >= 1 && count <= 100;
}

bool isValidRouterUrl(String rawUrl) {
  final trimmed = rawUrl.trim();
  if (trimmed.isEmpty) return false;
  final uri = Uri.tryParse(trimmed);
  return uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty;
}

bool isBroadcastHost(String rawHost) {
  final host = normalizeHostInput(rawHost);
  if (host == '255.255.255.255') return true;
  final parsed = InternetAddress.tryParse(host);
  if (parsed == null || parsed.type != InternetAddressType.IPv4) return false;
  return parsed.rawAddress.last == 255;
}

String? subnetBroadcastForIp(String rawIp) {
  final parsed = InternetAddress.tryParse(rawIp.trim());
  if (parsed == null || parsed.type != InternetAddressType.IPv4) return null;
  final bytes = parsed.rawAddress;
  return '${bytes[0]}.${bytes[1]}.${bytes[2]}.255';
}
