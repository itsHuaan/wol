import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

class AppUpdateRelease {
  const AppUpdateRelease({
    required this.tag,
    required this.version,
    required this.versionCode,
    required this.releaseNotes,
    required this.downloadUrl,
    required this.fileName,
    required this.fileSize,
  });

  final String tag;
  final String version;
  final int versionCode;
  final String releaseNotes;
  final Uri downloadUrl;
  final String fileName;
  final int fileSize;
}

/// Checks public GitHub releases and downloads the matching Android APK.
class AppUpdateService {
  AppUpdateService({HttpClient Function()? createHttpClient})
    : _createHttpClient = createHttpClient ?? (() => HttpClient());

  static const _platform = MethodChannel('com.itshuaan.wol/storage');
  static const _repository = 'itsHuaan/wol';
  static final _versionPattern = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)$');

  final HttpClient Function() _createHttpClient;

  Future<String> getInstalledVersion() async {
    final appInfo = await _platform.invokeMapMethod<String, dynamic>(
      'getAppInfo',
    );
    final version = appInfo?['versionName']?.toString().trim() ?? '';
    if (version.isEmpty) {
      throw const FormatException('Could not read app version.');
    }
    return version;
  }

  Future<AppUpdateRelease?> checkForUpdate() async {
    final appInfo = await _platform.invokeMapMethod<String, dynamic>(
      'getAppInfo',
    );
    if (appInfo == null) {
      throw const FormatException('Could not read app version.');
    }

    final installedVersion = appInfo['versionName']?.toString() ?? '';
    final installedVersionCode = _toInt(appInfo['versionCode']);

    final client = _createHttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final request = await client.getUrl(
        Uri.https('api.github.com', '/repos/$_repository/releases/latest'),
      );
      request.headers
        ..set(HttpHeaders.acceptHeader, 'application/vnd.github+json')
        ..set(HttpHeaders.userAgentHeader, 'WoL-Android-App');
      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );
      final responseBody = await utf8.decoder.bind(response).join();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'GitHub returned HTTP ${response.statusCode} while checking for updates.',
        );
      }

      final decoded = jsonDecode(responseBody);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException(
          'GitHub returned an invalid release response.',
        );
      }

      final tag = decoded['tag_name']?.toString() ?? '';
      final releaseVersion = _versionParts(tag);
      if (releaseVersion == null) {
        throw FormatException('Release tag "$tag" is not a supported version.');
      }

      final assets = decoded['assets'];
      if (assets is! List) {
        throw const FormatException('The GitHub release has no APK assets.');
      }
      final assetName = 'wol-$tag.apk';
      Map<String, dynamic>? apkAsset;
      Map<String, dynamic>? manifestAsset;
      for (final asset in assets) {
        if (asset is! Map<String, dynamic>) continue;
        if (asset['name'] == assetName) apkAsset = asset;
        if (asset['name'] == 'wol-$tag.json') manifestAsset = asset;
      }
      if (apkAsset == null) {
        throw FormatException('The release does not contain $assetName.');
      }

      final downloadUrl = Uri.tryParse(
        apkAsset['browser_download_url']?.toString() ?? '',
      );
      if (downloadUrl == null || downloadUrl.scheme != 'https') {
        throw const FormatException('The APK download URL is invalid.');
      }
      var latestVersionCode = 0;
      if (manifestAsset != null) {
        final manifestUrl = Uri.tryParse(
          manifestAsset['browser_download_url']?.toString() ?? '',
        );
        if (manifestUrl == null || manifestUrl.scheme != 'https') {
          throw const FormatException(
            'The release version manifest URL is invalid.',
          );
        }
        final manifestRequest = await client.getUrl(manifestUrl);
        manifestRequest.headers
          ..set(HttpHeaders.acceptHeader, 'application/octet-stream')
          ..set(HttpHeaders.userAgentHeader, 'WoL-Android-App');
        final manifestResponse = await manifestRequest.close().timeout(
          const Duration(seconds: 30),
        );
        if (manifestResponse.statusCode != HttpStatus.ok) {
          throw HttpException(
            'GitHub returned HTTP ${manifestResponse.statusCode} while reading release metadata.',
          );
        }
        final manifestText = await utf8.decoder.bind(manifestResponse).join();
        final manifest = jsonDecode(manifestText);
        if (manifest is! Map<String, dynamic> || manifest['tag'] != tag) {
          throw const FormatException(
            'The GitHub release version manifest is invalid.',
          );
        }
        latestVersionCode = _toInt(manifest['buildNumber']);
      }
      final installedParts = _versionParts(installedVersion);
      final comparison = installedParts == null
          ? 1
          : _compareVersions(releaseVersion, installedParts);
      if (comparison < 0 ||
          (comparison == 0 && latestVersionCode <= installedVersionCode)) {
        return null;
      }

      return AppUpdateRelease(
        tag: tag,
        version: tag.replaceFirst(RegExp(r'^v'), ''),
        versionCode: latestVersionCode,
        releaseNotes: decoded['body']?.toString().trim() ?? '',
        downloadUrl: downloadUrl,
        fileName: assetName,
        fileSize: _toInt(apkAsset['size']),
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<String> downloadApk(
    AppUpdateRelease release, {
    required void Function(int receivedBytes, int totalBytes) onProgress,
  }) async {
    final cachePath = await _platform.invokeMethod<String>('getCacheDir');
    if (cachePath == null || cachePath.isEmpty) {
      throw const FileSystemException(
        'Could not access the app cache directory.',
      );
    }

    final updatesDirectory = Directory(
      '$cachePath${Platform.pathSeparator}updates',
    );
    await updatesDirectory.create(recursive: true);
    final file = File(
      '${updatesDirectory.path}${Platform.pathSeparator}${release.fileName}',
    );

    final client = _createHttpClient()
      ..connectionTimeout = const Duration(seconds: 30);
    try {
      final request = await client.getUrl(release.downloadUrl);
      request.headers.set(HttpHeaders.userAgentHeader, 'WoL-Android-App');
      request.headers.set(HttpHeaders.acceptHeader, 'application/octet-stream');
      final response = await request.close().timeout(
        const Duration(minutes: 2),
      );
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'GitHub returned HTTP ${response.statusCode} while downloading the update.',
          uri: release.downloadUrl,
        );
      }

      final totalBytes = response.contentLength > 0
          ? response.contentLength
          : release.fileSize;
      var receivedBytes = 0;
      final sink = file.openWrite();
      try {
        await for (final chunk in response) {
          sink.add(chunk);
          receivedBytes += chunk.length;
          onProgress(receivedBytes, totalBytes);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      if (receivedBytes == 0 ||
          (release.fileSize > 0 && receivedBytes != release.fileSize)) {
        await file.delete().catchError((_) => file);
        throw const FileSystemException('The downloaded APK is incomplete.');
      }
      return file.path;
    } catch (_) {
      if (await file.exists()) await file.delete();
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  Future<bool> canInstallPackages() async =>
      await _platform.invokeMethod<bool>('canInstallPackages') ?? false;

  Future<void> openInstallPermissionSettings() async {
    await _platform.invokeMethod<void>('openInstallPermissionSettings');
  }

  Future<bool> installApk(String path) async =>
      await _platform.invokeMethod<bool>('installApk', <String, Object>{
        'path': path,
      }) ??
      false;

  static List<int>? _versionParts(String value) {
    final match = _versionPattern.firstMatch(value.trim());
    if (match == null) return null;
    return [
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    ];
  }

  static int _compareVersions(List<int> left, List<int> right) {
    for (var i = 0; i < 3; i++) {
      final comparison = left[i].compareTo(right[i]);
      if (comparison != 0) return comparison;
    }
    return 0;
  }

  static int _toInt(Object? value) =>
      value is int ? value : int.tryParse(value?.toString() ?? '') ?? 0;
}
