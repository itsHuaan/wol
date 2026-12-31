import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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
    required this.sha256,
    this.cachedApkPath,
  });

  final String tag;
  final String version;
  final int versionCode;
  final String releaseNotes;
  final Uri downloadUrl;
  final String fileName;
  final int fileSize;
  final String sha256;
  final String? cachedApkPath;
}

/// Checks signed GitHub releases and downloads the matching Android APK.
class AppUpdateService {
  AppUpdateService({HttpClient Function()? createHttpClient})
    : _createHttpClient = createHttpClient ?? (() => HttpClient());

  static const _platform = MethodChannel('com.itshuaan.wol/storage');
  static const _repository = 'itsHuaan/wol';
  static const _packageName = 'com.itshuaan.wol';
  static const _releaseCertificateSha256 =
      '9fa2894e2f699bb2d2fa9abbd1db43097d50a828da7a0e8eeca1bbce5b8e1bd7';
  static final _versionPattern = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)$');
  static final _sha256Pattern = RegExp(r'^[0-9a-fA-F]{64}$');
  static const _releaseAssetHosts = {
    'github.com',
    'release-assets.githubusercontent.com',
  };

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
    try {
      return await _checkForUpdate();
    } finally {
      // APKs used to accumulate here because completed downloads were never
      // removed. Keep this migration cleanup scoped to the updater's folder.
      await _clearLegacyUpdateCache();
    }
  }

  Future<AppUpdateRelease?> _checkForUpdate() async {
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
      final responseBody = await utf8.decoder
          .bind(response.timeout(const Duration(seconds: 30)))
          .join();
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
      final manifestName = 'wol-$tag.json';
      final signatureName = '$manifestName.sig';
      final apkAsset = _findAsset(assets, assetName);
      final manifestAsset = _findAsset(assets, manifestName);
      final signatureAsset = _findAsset(assets, signatureName);
      if (apkAsset == null || manifestAsset == null || signatureAsset == null) {
        throw FormatException(
          'The release is missing a signed APK, manifest, or manifest signature.',
        );
      }

      final downloadUrl = _releaseAssetUrl(
        apkAsset['browser_download_url'],
        tag,
        assetName,
      );
      final manifestUrl = _releaseAssetUrl(
        manifestAsset['browser_download_url'],
        tag,
        manifestName,
      );
      final signatureUrl = _releaseAssetUrl(
        signatureAsset['browser_download_url'],
        tag,
        signatureName,
      );

      final manifestBytes = await _readReleaseAsset(
        client,
        manifestUrl,
        maxBytes: 32 * 1024,
      );
      final signatureText = utf8.decode(
        await _readReleaseAsset(client, signatureUrl, maxBytes: 1024),
      );
      final signatureBytes = base64.decode(signatureText.trim());
      final isManifestTrusted =
          await _platform.invokeMethod<bool>('verifyReleaseManifest', {
            'manifest': Uint8List.fromList(manifestBytes),
            'signature': Uint8List.fromList(signatureBytes),
          }) ??
          false;
      if (!isManifestTrusted) {
        throw const FormatException(
          'The release manifest signature is invalid.',
        );
      }

      final manifest = jsonDecode(utf8.decode(manifestBytes));
      if (manifest is! Map<String, dynamic>) {
        throw const FormatException('The signed release manifest is invalid.');
      }

      final releaseVersionName = tag.replaceFirst(RegExp(r'^v'), '');
      final versionCode = _toInt(manifest['buildNumber']);
      final apkSize = _toInt(manifest['apkSize']);
      final apkSha256 = manifest['apkSha256']?.toString().toLowerCase() ?? '';
      final releaseCertificate =
          manifest['signingCertificateSha256']?.toString().toLowerCase() ?? '';
      if (manifest['tag'] != tag ||
          manifest['version'] != releaseVersionName ||
          manifest['packageName'] != _packageName ||
          manifest['apkFileName'] != assetName ||
          releaseCertificate != _releaseCertificateSha256 ||
          versionCode <= 0 ||
          apkSize <= 0 ||
          !_sha256Pattern.hasMatch(apkSha256) ||
          _toInt(apkAsset['size']) != apkSize) {
        throw const FormatException(
          'The signed release manifest does not match the GitHub release.',
        );
      }

      final installedParts = _versionParts(installedVersion);
      final comparison = installedParts == null
          ? 1
          : _compareVersions(releaseVersion, installedParts);
      if (comparison < 0 ||
          (comparison == 0 && versionCode <= installedVersionCode)) {
        await _removeSavedUpdates();
        return null;
      }

      final release = AppUpdateRelease(
        tag: tag,
        version: releaseVersionName,
        versionCode: versionCode,
        releaseNotes: decoded['body']?.toString().trim() ?? '',
        downloadUrl: downloadUrl,
        fileName: assetName,
        fileSize: apkSize,
        sha256: apkSha256,
      );
      final cachedApkPath = await _prepareCachedApk(release);
      return AppUpdateRelease(
        tag: release.tag,
        version: release.version,
        versionCode: release.versionCode,
        releaseNotes: release.releaseNotes,
        downloadUrl: release.downloadUrl,
        fileName: release.fileName,
        fileSize: release.fileSize,
        sha256: release.sha256,
        cachedApkPath: cachedApkPath,
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<String> downloadApk(
    AppUpdateRelease release, {
    required void Function(int receivedBytes, int totalBytes) onProgress,
  }) async {
    final expectedUrl = _releaseAssetUrl(
      release.downloadUrl.toString(),
      release.tag,
      release.fileName,
    );
    if (expectedUrl != release.downloadUrl ||
        !_sha256Pattern.hasMatch(release.sha256) ||
        release.fileSize <= 0) {
      throw const FormatException('The signed release information is invalid.');
    }

    final updatesDirectory = await _updatesDirectory();
    await updatesDirectory.create(recursive: true);
    await _removeOtherUpdateFiles(updatesDirectory, release.fileName);
    final file = File(
      '${updatesDirectory.path}${Platform.pathSeparator}${release.fileName}',
    );
    if (await _isTrustedApk(file, release)) return file.path;
    if (await file.exists()) await file.delete();
    final temporaryFile = File('${file.path}.download');
    if (await temporaryFile.exists()) await temporaryFile.delete();

    final client = _createHttpClient()
      ..connectionTimeout = const Duration(seconds: 30);
    try {
      final response = await _openReleaseAsset(
        client,
        release.downloadUrl,
        timeout: const Duration(minutes: 2),
      );

      final sink = temporaryFile.openWrite();
      var receivedBytes = 0;
      try {
        await for (final chunk in response.timeout(
          const Duration(minutes: 2),
        )) {
          sink.add(chunk);
          receivedBytes += chunk.length;
          onProgress(receivedBytes, release.fileSize);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      if (receivedBytes != release.fileSize) {
        throw const FileSystemException('The downloaded APK is incomplete.');
      }

      final isApkTrusted =
          await _platform.invokeMethod<bool>('verifyUpdateApk', {
            'path': temporaryFile.path,
            'sha256': release.sha256,
            'version': release.version,
            'versionCode': release.versionCode,
          }) ??
          false;
      if (!isApkTrusted) {
        throw const FileSystemException(
          'The downloaded APK failed release verification.',
        );
      }
      await temporaryFile.rename(file.path);
      return file.path;
    } catch (_) {
      if (await temporaryFile.exists()) await temporaryFile.delete();
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  Future<Directory> _updatesDirectory() async {
    final filesPath = await _platform.invokeMethod<String>('getFilesDir');
    if (filesPath == null || filesPath.isEmpty) {
      throw const FileSystemException(
        'Could not access the app files directory.',
      );
    }
    return Directory('$filesPath${Platform.pathSeparator}updates');
  }

  Future<String?> _prepareCachedApk(AppUpdateRelease release) async {
    final updatesDirectory = await _updatesDirectory();
    await updatesDirectory.create(recursive: true);
    await _removeOtherUpdateFiles(updatesDirectory, release.fileName);

    final savedApk = File(
      '${updatesDirectory.path}${Platform.pathSeparator}${release.fileName}',
    );
    if (await _isTrustedApk(savedApk, release)) return savedApk.path;
    if (await savedApk.exists()) await savedApk.delete();

    // Migrate a verified APK downloaded by an older app build before removing
    // its cache directory.
    final cachePath = await _platform.invokeMethod<String>('getCacheDir');
    if (cachePath == null || cachePath.isEmpty) return null;
    final legacyApk = File(
      '$cachePath${Platform.pathSeparator}updates${Platform.pathSeparator}${release.fileName}',
    );
    if (!await _isTrustedApk(legacyApk, release)) return null;

    await legacyApk.copy(savedApk.path);
    if (await _isTrustedApk(savedApk, release)) return savedApk.path;
    if (await savedApk.exists()) await savedApk.delete();
    return null;
  }

  Future<bool> _isTrustedApk(File file, AppUpdateRelease release) async {
    try {
      if (!await file.exists() || await file.length() != release.fileSize) {
        return false;
      }
      return await _platform.invokeMethod<bool>('verifyUpdateApk', {
            'path': file.path,
            'sha256': release.sha256,
            'version': release.version,
            'versionCode': release.versionCode,
          }) ??
          false;
    } on FileSystemException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> _removeOtherUpdateFiles(
    Directory directory,
    String keepFileName,
  ) async {
    if (!await directory.exists()) return;
    await for (final entity in directory.list(followLinks: false)) {
      if (entity is File && entity.uri.pathSegments.last == keepFileName) {
        continue;
      }
      await entity.delete(recursive: true);
    }
  }

  Future<void> _removeSavedUpdates() async {
    try {
      final directory = await _updatesDirectory();
      if (await directory.exists()) await directory.delete(recursive: true);
    } on FileSystemException {
      // Cleanup must not prevent checking or installing an update.
    }
  }

  Future<void> _clearLegacyUpdateCache() async {
    try {
      final cachePath = await _platform.invokeMethod<String>('getCacheDir');
      if (cachePath == null || cachePath.isEmpty) return;
      final directory = Directory('$cachePath${Platform.pathSeparator}updates');
      if (await directory.exists()) await directory.delete(recursive: true);
    } on Object {
      // Cache cleanup is best effort and must not mask update check errors.
    }
  }

  Future<bool> canInstallPackages() async =>
      await _platform.invokeMethod<bool>('canInstallPackages') ?? false;

  Future<void> openInstallPermissionSettings() async {
    await _platform.invokeMethod<void>('openInstallPermissionSettings');
  }

  Future<bool> installApk(String path, AppUpdateRelease release) async =>
      await _platform.invokeMethod<bool>('installApk', <String, Object>{
        'path': path,
        'sha256': release.sha256,
        'version': release.version,
        'versionCode': release.versionCode,
      }) ??
      false;

  static Map<String, dynamic>? _findAsset(List assets, String name) {
    for (final asset in assets) {
      if (asset is Map<String, dynamic> && asset['name'] == name) return asset;
    }
    return null;
  }

  static Uri _releaseAssetUrl(Object? value, String tag, String fileName) {
    final uri = Uri.tryParse(value?.toString() ?? '');
    final expectedPath = '/$_repository/releases/download/$tag/$fileName';
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'github.com' ||
        uri.userInfo.isNotEmpty ||
        (uri.hasPort && uri.port != 443) ||
        uri.path != expectedPath ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const FormatException('The GitHub release asset URL is invalid.');
    }
    return uri;
  }

  static Future<Uint8List> _readReleaseAsset(
    HttpClient client,
    Uri uri, {
    required int maxBytes,
  }) async {
    final response = await _openReleaseAsset(
      client,
      uri,
      timeout: const Duration(seconds: 30),
    );

    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.timeout(const Duration(seconds: 30))) {
      if (bytes.length + chunk.length > maxBytes) {
        throw const FormatException('A release metadata asset is too large.');
      }
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }

  static Future<HttpClientResponse> _openReleaseAsset(
    HttpClient client,
    Uri uri, {
    required Duration timeout,
  }) async {
    var currentUri = uri;
    for (var redirectCount = 0; redirectCount <= 3; redirectCount++) {
      if (currentUri.scheme != 'https' ||
          !_releaseAssetHosts.contains(currentUri.host) ||
          currentUri.userInfo.isNotEmpty ||
          (currentUri.hasPort && currentUri.port != 443)) {
        throw const FormatException(
          'The GitHub asset redirected to an untrusted host.',
        );
      }

      final request = await client.getUrl(currentUri);
      request.followRedirects = false;
      request.headers
        ..set(HttpHeaders.acceptHeader, 'application/octet-stream')
        ..set(HttpHeaders.userAgentHeader, 'WoL-Android-App');
      final response = await request.close().timeout(timeout);
      if (response.statusCode == HttpStatus.ok) return response;

      const redirectStatuses = {
        HttpStatus.movedPermanently,
        HttpStatus.found,
        HttpStatus.seeOther,
        HttpStatus.temporaryRedirect,
        HttpStatus.permanentRedirect,
      };
      if (!redirectStatuses.contains(response.statusCode)) {
        throw HttpException(
          'GitHub returned HTTP ${response.statusCode} while reading a release asset.',
          uri: currentUri,
        );
      }

      final location = response.headers.value(HttpHeaders.locationHeader);
      await response.timeout(timeout).drain<void>();
      if (location == null) {
        throw const HttpException('The GitHub release redirect is incomplete.');
      }
      currentUri = currentUri.resolve(location);
    }

    throw const HttpException('The GitHub release redirected too many times.');
  }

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
