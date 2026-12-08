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
  if (InternetAddress.tryParse(host) != null) return true;
  // Valid DNS hostname / DDNS label syntax without whitespace or control chars.
  final hostnameRegex = RegExp(
    r'^(?=.{1,253}$)[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)*\.?$',
  );
  return hostnameRegex.hasMatch(host);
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
