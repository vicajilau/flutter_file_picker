import 'dart:async';

import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'android_platform_file.dart';
import 'file_picker_android_options.dart';
import 'lost_file_picker_result.dart';

/// An implementation of [FilePickerPlatform] for Android.
class FilePickerAndroid extends FilePickerPlatform {
  /// Registers this class as the default instance of [FilePickerPlatform].
  static void registerWith() {
    FilePickerPlatform.instance = FilePickerAndroid();
  }

  static const String _tag = 'FilePickerAndroid';

  /// The method channel used to interact with the native platform.
  @visibleForTesting
  final methodChannel = const MethodChannel(
    'miguelruivo.flutter.plugins.filepicker',
    StandardMethodCodec(),
  );

  /// The event channel used to receive real-time updates from the native platform.
  static const EventChannel _sharedEventChannel = EventChannel(
    'miguelruivo.flutter.plugins.filepickerevent',
  );

  // Share the messenger handler so overlapping calls cannot remove it.
  static final Stream<dynamic> _statusEvents = _sharedEventChannel
      .receiveBroadcastStream();

  @visibleForTesting
  final eventChannel = _sharedEventChannel;

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const FilePickerAndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    final files = await _pickFilesInternal(
      allowMultiple: false,
      dialogTitle: dialogTitle,
      initialDirectory: initialDirectory,
      type: type,
      allowedExtensions: allowedExtensions,
      onFileLoading: onFileLoading,
      compressionQuality: compressionQuality,
      androidOptions: androidOptions,
    );
    return files.firstOrNull;
  }

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const FilePickerAndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    return _pickFilesInternal(
      allowMultiple: true,
      dialogTitle: dialogTitle,
      initialDirectory: initialDirectory,
      type: type,
      allowedExtensions: allowedExtensions,
      onFileLoading: onFileLoading,
      compressionQuality: compressionQuality,
      androidOptions: androidOptions,
    );
  }

  Future<List<PlatformFile>> _pickFilesInternal({
    required bool allowMultiple,
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const FilePickerAndroidOptions(),
  }) async {
    final String typeName = type.name;
    StreamSubscription<Object?>? eventSubscription;
    // The native side reports the end of a pick itself, also when it is
    // canceled or fails. The call only adds it when that did not happen.
    var reportedDone = false;

    try {
      if (onFileLoading != null) {
        eventSubscription = _statusEvents.listen(
          (data) {
            if (data is! bool) return;
            if (!data) {
              reportedDone = true;
            }
            onFileLoading(
              data ? FilePickerStatus.picking : FilePickerStatus.done,
            );
          },
          // A status update that fails is not worth failing the call over,
          // and throwing here only surfaced as an uncaught error.
          onError: (_) {},
        );
      }

      final Map<String, Object?>? safOptionsMap = switch (androidOptions) {
        FilePickerAndroidOptions opts => opts.safOptions.toMap(),
        _ => null,
      };

      final List<Map>? result = await methodChannel.invokeListMethod(typeName, {
        'allowMultipleSelection': allowMultiple,
        'allowedExtensions': allowedExtensions,
        'compressionQuality': compressionQuality,
        'androidSafOptions': safOptionsMap,
      });

      if (result == null) {
        return [];
      }

      final platformFiles = <PlatformFile>[];
      for (final Map platformFileMap in result) {
        platformFiles.add(AndroidPlatformFile.fromMap(platformFileMap));
      }

      return platformFiles;
    } finally {
      await eventSubscription?.cancel();
      if (!reportedDone) {
        onFileLoading?.call(FilePickerStatus.done);
      }
    }
  }

  @override
  Future<List<String>> pickFileAndDirectoryPaths({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
  }) async {
    final files = await pickFiles(
      dialogTitle: dialogTitle,
      initialDirectory: initialDirectory,
      type: type,
      allowedExtensions: allowedExtensions,
    );
    return files.map((e) => e.path).nonNulls.toList();
  }

  /// Returns the `content://` tree URI of the picked directory, which is
  /// what the Storage Access Framework grants access through.
  ///
  /// Without [FilePickerAndroidOptions], the grant is transient and read
  /// only, the defaults of [AndroidSAFOptions].
  ///
  /// Unlike [getDirectoryPath], a failure is thrown as a
  /// [PlatformException], and `null` only means the user canceled.
  @override
  Future<Uri?> pickDirectory({
    String? dialogTitle,
    String? initialDirectory,
    AndroidOptions androidOptions = const FilePickerAndroidOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    final safOptions = switch (androidOptions) {
      FilePickerAndroidOptions opts => opts.safOptions,
      _ => const AndroidSAFOptions(),
    };

    final uri = await methodChannel.invokeMethod<String>('dir', {
      'androidSafOptions': safOptions.toMap(),
    });

    return uri == null ? null : Uri.parse(uri);
  }

  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    String? initialDirectory,
    AndroidOptions androidOptions = const FilePickerAndroidOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    try {
      final Map<String, Object?>? safOptionsMap = switch (androidOptions) {
        FilePickerAndroidOptions opts => opts.safOptions.toMap(),
        _ => null,
      };

      return await methodChannel.invokeMethod<String>('dir', {
        'androidSafOptions': safOptionsMap,
      });
    } on PlatformException catch (ex) {
      if (ex.code == "unknown_path") {
        print(
          '[$_tag] Could not resolve directory path. Maybe it\'s a protected one or unsupported (such as Downloads folder). Make sure that you are on SDK 21 or above.',
        );
      }
      print(
        '[$_tag] getDirectoryPath() failed with ${ex.code} (${ex.message}) and returns null, as for a cancel. Use pickDirectory() to get the error.',
      );
    }
    return null;
  }

  /// Recovers the files picked before Android destroyed the activity, or the
  /// whole app process, while the file picker was open, or `null` if there is
  /// nothing to recover.
  ///
  /// Only `pickFile()` and `pickFiles()` can be recovered. The outcome is
  /// delivered once, and only the most recent lost pick is kept. Call it
  /// early, for example in the `initState` of the screen that started the
  /// pick, which a `RestorationScope` can bring back:
  ///
  /// ```dart
  /// if (FilePickerPlatform.instance case final FilePickerAndroid android) {
  ///   final lost = await android.retrieveLostData();
  /// }
  /// ```
  Future<LostFilePickerResult?> retrieveLostData() async {
    final Map<Object?, Object?>? data = await methodChannel
        .invokeMapMethod<Object?, Object?>('retrieveLostData');
    if (data == null) return null;

    if (data['errorCode'] case final String code) {
      return LostFilePickerResult(
        exception: PlatformException(
          code: code,
          message: data['errorMessage'] as String?,
        ),
      );
    }

    final files = (data['files'] as List<Object?>?) ?? const [];
    return LostFilePickerResult(
      files: [
        for (final file in files.whereType<Map<Object?, Object?>>())
          AndroidPlatformFile.fromMap(file),
      ],
    );
  }

  @override
  Future<void> clearTemporaryFiles() async {
    await methodChannel.invokeMethod<void>('clear');
  }

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    StreamSubscription<Object?>? eventSubscription;
    // As in the pick, the native side reports the end of the save itself.
    var reportedDone = false;
    try {
      if (onFileSaving != null) {
        onFileSaving(FilePickerStatus.picking);
        eventSubscription = _statusEvents.listen(
          (data) {
            if (data is! bool) return;
            if (!data) {
              reportedDone = true;
            }
            onFileSaving(
              data ? FilePickerStatus.picking : FilePickerStatus.done,
            );
          },
          // A status update that fails is not worth failing the call over,
          // and throwing here only surfaced as an uncaught error.
          onError: (_) {},
        );
      }

      final String? savedPath = await methodChannel
          .invokeMethod<String>("save", {
            "fileName": fileName,
            "fileType": mimeType,
            "initialDirectory": initialDirectory,
            "bytes": bytes,
          });

      if (savedPath == null) return null;
      return Uri.tryParse(savedPath) ?? Uri.file(savedPath);
    } finally {
      // Also when saving fails, so the app does not stay in the picking state.
      await eventSubscription?.cancel();
      if (!reportedDone) {
        onFileSaving?.call(FilePickerStatus.done);
      }
    }
  }

  /// The maximum chunk size for [saveFileFromStream].
  ///
  /// This is 4 MiB. A chunk is held twice while it crosses the channel, once in
  /// Dart and once on Android, so it stays small, and a bigger one means fewer
  /// calls for a large file.
  ///
  /// A bigger chunk of the stream is cut in pieces, so none of them needs more
  /// than this much memory on either side.
  @visibleForTesting
  static const int saveChunkSize = 4 * 1024 * 1024;

  @override
  bool get supportsSaveFileFromStream => true;

  @override
  Future<Uri?> saveFileFromStream({
    required String fileName,
    required Stream<Uint8List> data,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    onFileSaving?.call(FilePickerStatus.picking);
    try {
      final int? id = await methodChannel.invokeMethod<int>('openSaveStream', {
        'fileName': fileName,
        'fileType': mimeType,
        'initialDirectory': initialDirectory,
      });

      // The user canceled the dialog.
      if (id == null) return null;

      try {
        await for (final Uint8List chunk in data) {
          for (var start = 0; start < chunk.length; start += saveChunkSize) {
            final int end = start + saveChunkSize < chunk.length
                ? start + saveChunkSize
                : chunk.length;
            await methodChannel.invokeMethod<void>('writeSaveStream', {
              'id': id,
              'bytes': Uint8List.sublistView(chunk, start, end),
            });
          }
        }
        final String? savedPath = await methodChannel.invokeMethod<String>(
          'closeSaveStream',
          {'id': id},
        );
        if (savedPath == null) return null;
        return Uri.tryParse(savedPath) ?? Uri.file(savedPath);
      } catch (_) {
        // A document the user chose to replace is kept, only one created for
        // this save is removed.
        await methodChannel.invokeMethod<void>('abortSaveStream', {'id': id});
        rethrow;
      }
    } finally {
      onFileSaving?.call(FilePickerStatus.done);
    }
  }

  /// Releases the given Storage Access Framework [uri] grant on Android.
  Future<void> releaseSAFGrant(String uri) async {
    await methodChannel.invokeMethod('releaseSafGrant', {'uri': uri});
  }
}
