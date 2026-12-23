import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../network/api_client.dart';
import 'common_widgets.dart';
import 'file_writer_stub.dart' if (dart.library.io) 'file_writer_io.dart';

class PickedFileInfo {
  const PickedFileInfo({
    required this.name,
    this.path,
    this.bytes,
  });

  final String? path;
  final Uint8List? bytes;
  final String name;

  Future<MultipartFile> toMultipartFile() async {
    if (bytes != null && (kIsWeb || path == null || path!.isEmpty)) {
      return MultipartFile.fromBytes(bytes!, filename: name);
    }
    if (path != null && path!.isNotEmpty) {
      return MultipartFile.fromFile(path!, filename: name);
    }
    throw StateError('No file bytes or path available for $name');
  }
}

class FileHelpers {
  const FileHelpers._();

  static final ImagePicker _imagePicker = ImagePicker();

  static Future<PickedFileInfo?> pickImage(
    BuildContext context, {
    ImageSource source = ImageSource.gallery,
  }) async {
    try {
      final file = await _imagePicker.pickImage(
        source: source,
        imageQuality: 85,
      );
      if (file == null) return null;
      final bytes = kIsWeb ? await file.readAsBytes() : null;
      return PickedFileInfo(
        path: kIsWeb ? null : file.path,
        bytes: bytes,
        name: file.name,
      );
    } catch (e) {
      if (context.mounted) {
        showAppSnackBar(context, 'Failed to pick image: $e', isError: true);
      }
      return null;
    }
  }

  static Future<PickedFileInfo?> pickAnyFile(
    BuildContext context, {
    List<String>? allowedExtensions,
  }) async {
    try {
      final result = await FilePicker.pickFiles(
        type: allowedExtensions == null ? FileType.any : FileType.custom,
        allowedExtensions: allowedExtensions,
      );
      final file = result.singleOrNull;
      if (file == null) return null;
      if (!kIsWeb && file.path == null) return null;
      final bytes = kIsWeb ? await file.readAsBytes() : null;
      return PickedFileInfo(
        path: kIsWeb ? null : file.path,
        bytes: bytes,
        name: file.name,
      );
    } catch (e) {
      if (context.mounted) {
        showAppSnackBar(context, 'Failed to pick file: $e', isError: true);
      }
      return null;
    }
  }

  static Future<PickedFileInfo?> showMediaSourceSheet(
    BuildContext context, {
    bool allowDocuments = true,
  }) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.of(ctx).pop('gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take Photo'),
              onTap: () => Navigator.of(ctx).pop('camera'),
            ),
            if (allowDocuments)
              ListTile(
                leading: const Icon(Icons.attach_file),
                title: const Text('Choose Document / File'),
                onTap: () => Navigator.of(ctx).pop('file'),
              ),
          ],
        ),
      ),
    );

    if (!context.mounted || choice == null) return null;
    switch (choice) {
      case 'gallery':
        return pickImage(context, source: ImageSource.gallery);
      case 'camera':
        return pickImage(context, source: ImageSource.camera);
      case 'file':
        return pickAnyFile(context);
      default:
        return null;
    }
  }

  static Future<void> downloadAndShare(
    BuildContext context, {
    required ApiClient apiClient,
    required String endpoint,
    required String fileName,
  }) async {
    try {
      showAppSnackBar(context, 'Downloading $fileName...');
      final bytes = await apiClient.downloadBytes(endpoint);
      final sanitized = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final savedPath = kIsWeb ? null : await writeTempBytes(sanitized, bytes);
      final xFile = savedPath != null
          ? XFile(savedPath)
          : XFile.fromData(bytes, name: sanitized);

      await SharePlus.instance.share(
        ShareParams(
          files: [xFile],
          subject: fileName,
        ),
      );
    } catch (e) {
      if (context.mounted) {
        showAppSnackBar(context, 'Download failed: $e', isError: true);
      }
    }
  }
}
