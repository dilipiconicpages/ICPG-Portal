import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class AppUpdateService {
  AppUpdateService._();

  static const String githubLatestReleaseUrl =
      'https://api.github.com/repos/dilipiconicpages/ICPG-Portal/releases?per_page=1';

  static Future<({String version, String buildNumber})> _getAppInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (info.version.trim().isNotEmpty) {
        return (version: info.version, buildNumber: info.buildNumber);
      }
    } catch (_) {}
    return (version: '1.0.4', buildNumber: '5');
  }

  static Future<String> getCurrentVersionLabel() async {
    final info = await _getAppInfo();
    return 'v${info.version} (${info.buildNumber})';
  }

  static Future<void> checkForUpdates(BuildContext context) async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final info = await _getAppInfo();

      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
          headers: {
            'Accept': 'application/vnd.github+json',
            if (!kIsWeb) 'User-Agent': 'ICPG-Portal-App',
          },
        ),
      );

      String rawTag = '';
      String notes = '';
      String apkUrl = '';

      try {
        final res = await dio.get<dynamic>(githubLatestReleaseUrl);
        final raw = res.data;
        final firstItem = (raw is List && raw.isNotEmpty) ? raw.first : raw;
        final map = firstItem is Map
            ? Map<String, dynamic>.from(firstItem)
            : <String, dynamic>{};

        rawTag = (map['tag_name'] ?? '').toString().trim();
        notes = (map['body'] ?? '').toString().trim();

        final assets = map['assets'];
        if (assets is List) {
          for (final a in assets) {
            if (a is Map) {
              final name = (a['name'] ?? '').toString().toLowerCase();
              final url = (a['browser_download_url'] ?? '').toString().trim();
              if (name.endsWith('.apk') && url.isNotEmpty) {
                apkUrl = url;
                break;
              }
            }
          }
        }
      } on DioException catch (e) {
        if (!kIsWeb && e.response?.statusCode == 403) {
          final webRes = await Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 15),
              followRedirects: true,
              maxRedirects: 5,
            ),
          ).head<dynamic>(
            'https://github.com/dilipiconicpages/ICPG-Portal/releases/latest',
          );
          final finalUrl = webRes.realUri.toString();
          final tagIdx = finalUrl.indexOf('/releases/tag/');
          if (tagIdx != -1) {
            rawTag = Uri.decodeComponent(
              finalUrl.substring(tagIdx + '/releases/tag/'.length),
            ).trim();
            if (rawTag.isNotEmpty) {
              apkUrl =
                  'https://github.com/dilipiconicpages/ICPG-Portal/releases/download/$rawTag/app-release.apk';
            }
          }
        } else {
          rethrow;
        }
      }

      if (context.mounted) Navigator.of(context, rootNavigator: true).pop();

      final latestVersion =
          rawTag.replaceFirst(RegExp(r'^[vV]'), '').split('+').first.trim();

      final hasUpdate = latestVersion.isNotEmpty &&
          _isNewerVersion(latestVersion, info.version);

      if (!context.mounted) return;

      if (!hasUpdate || apkUrl.isEmpty) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Up to Date'),
            content: Text(
              'You are already on the latest version (v${info.version}).',
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        return;
      }

      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (ctx) => _UpdateDialog(
          latestVersion: latestVersion,
          notes: notes,
          apkUrl: apkUrl,
          forceUpdate: false,
        ),
      );
    } on DioException catch (e) {
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        final msg = e.response?.statusCode == 403
            ? 'Update check is temporarily rate-limited by GitHub. Please try again in a few minutes.'
            : 'Could not check for updates (${e.response?.statusCode ?? e.type.name}).';
        showAppSnackBar(context, msg, isError: true);
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        showAppSnackBar(
          context,
          'Could not check for updates: $e',
          isError: true,
        );
      }
    }
  }

  static bool _isNewerVersion(String latest, String current) {
    final lParts = latest.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final cParts = current.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final len = lParts.length > cParts.length ? lParts.length : cParts.length;
    for (var i = 0; i < len; i++) {
      final l = i < lParts.length ? lParts[i] : 0;
      final c = i < cParts.length ? cParts[i] : 0;
      if (l > c) return true;
      if (l < c) return false;
    }
    return false;
  }
}

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({
    required this.latestVersion,
    required this.notes,
    required this.apkUrl,
    required this.forceUpdate,
  });

  final String latestVersion;
  final String notes;
  final String apkUrl;
  final bool forceUpdate;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  bool _downloading = false;
  double? _progress;
  String? _error;

  Future<void> _downloadAndInstall() async {
    if (kIsWeb || !Platform.isAndroid) {
      final uri = Uri.tryParse(widget.apkUrl);
      if (uri != null) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      if (mounted) Navigator.of(context).pop();
      return;
    }

    setState(() {
      _downloading = true;
      _progress = 0;
      _error = null;
    });

    try {
      final dir =
          (await getExternalStorageDirectory()) ??
          await getApplicationDocumentsDirectory();
      final savePath = '${dir.path}/icpg_portal_update.apk';
      final file = File(savePath);
      if (await file.exists()) await file.delete();

      final dlDio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 20),
          receiveTimeout: const Duration(minutes: 5),
          followRedirects: true,
          maxRedirects: 5,
        ),
      );
      await dlDio.download(
        widget.apkUrl,
        savePath,
        onReceiveProgress: (received, total) {
          if (total > 0 && mounted) {
            setState(() => _progress = received / total);
          }
        },
      );

      if (!await file.exists() || await file.length() == 0) {
        throw Exception('Downloaded APK file is missing or empty.');
      }

      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();

      final result = await OpenFilex.open(
        savePath,
        type: 'application/vnd.android.package-archive',
      );
      if (result.type != ResultType.done) {
        final uri = Uri.tryParse(widget.apkUrl);
        if (uri != null) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        } else {
          messenger.showSnackBar(
            SnackBar(
              content: Text('Installer error: ${result.message}'),
              backgroundColor: AppColors.danger,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _downloading = false;
          _error = 'Download failed: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pct = _progress != null ? '${(_progress! * 100).round()}%' : '';
    return AlertDialog(
      title: Text('Update Available (v${widget.latestVersion})'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.notes.isNotEmpty) ...[
            Text(widget.notes),
            const SizedBox(height: 12),
          ] else
            const Text('A new version of ICPG Portal is ready to install.'),
          if (_downloading) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(value: _progress),
            const SizedBox(height: 6),
            Text(
              'Downloading update... $pct',
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: const TextStyle(fontSize: 12, color: AppColors.danger),
            ),
          ],
        ],
      ),
      actions: [
        if (!widget.forceUpdate && !_downloading)
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Later'),
          ),
        FilledButton.icon(
          onPressed: _downloading ? null : _downloadAndInstall,
          icon: const Icon(Icons.system_update, size: 18),
          label: Text(_downloading ? 'Downloading...' : 'Download & Install'),
        ),
      ],
    );
  }
}

