/// @docImport 'dart:ui';
library;

import 'dart:async';
import 'dart:io';

import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'darwin_platform_file.dart';
import 'package:file_picker_platform_interface/internal.dart';

/// An implementation of [FilePickerPlatform] for Apple platforms (iOS and macOS).
class FilePickerDarwin extends FilePickerPlatform {
  /// Registers this class as the default instance of [FilePickerPlatform].
  static void registerWith() {
    FilePickerPlatform.instance = FilePickerDarwin();
  }

  /// Creates a picker whose macOS panels attach to the window of the
  /// [FlutterView] with the given [viewId].
  ///
  /// Without a [viewId], panels attach to the key window, or open as a
  /// standalone modal window when no Flutter window is visible. With one, a
  /// picker whose window is closed or hidden throws a [PlatformException] with
  /// the code `window_not_found`. Ignored on iOS.
  ///
  /// ```dart
  /// final picker = FilePickerDarwin(viewId: View.of(context).viewId);
  /// final path = await picker.getDirectoryPath();
  /// ```
  FilePickerDarwin({this.viewId});

  /// The [FlutterView.viewId] of the view whose window owns this picker's
  /// panels on macOS.
  final int? viewId;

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

  // A shared stream keeps overlapping requests from replacing or removing
  // the messenger-level event handler.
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
    void Function(FilePickerStatus status)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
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
      darwinOptions: darwinOptions,
    );
    return files.firstOrNull;
  }

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    void Function(FilePickerStatus status)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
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
      darwinOptions: darwinOptions,
    );
  }

  Future<List<PlatformFile>> _pickFilesInternal({
    required bool allowMultiple,
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    void Function(FilePickerStatus status)? onFileLoading,
    int compressionQuality = 0,
    DarwinOptions darwinOptions = const DarwinOptions(),
  }) async {
    darwinOptions.validate(compressionQuality);

    final String typeName = type.name;
    StreamSubscription<Object?>? eventSubscription;

    try {
      if (onFileLoading != null) {
        eventSubscription = _statusEvents.listen(
          (data) {
            if (data is! bool) return;
            onFileLoading(
              data ? FilePickerStatus.picking : FilePickerStatus.done,
            );
          },
          // A status update that fails is not worth failing the call over,
          // and throwing here only surfaced as an uncaught error.
          onError: (_) {},
        );
      }

      final List<Map<Object?, Object?>>? result = await methodChannel
          .invokeListMethod<Map<Object?, Object?>>(typeName, {
            'viewId': ?viewId,
            'allowMultipleSelection': allowMultiple,
            'allowedExtensions': allowedExtensions,
            'compressionQuality': compressionQuality,
            'assetRepresentationMode':
                darwinOptions.assetRepresentationMode.name,
            'acceptLabel': darwinOptions.acceptLabel,
            'orderedSelection': darwinOptions.orderedSelection,
            'copyMedia': darwinOptions.copyMedia,
            'dialogTitle': dialogTitle,
            'initialDirectory': initialDirectory,
          });

      if (result == null) {
        return [];
      }

      final platformFiles = <PlatformFile>[];
      for (final Map<Object?, Object?> platformFileMap in result) {
        platformFiles.add(DarwinPlatformFile.fromMap(platformFileMap));
      }

      return platformFiles;
    } finally {
      await eventSubscription?.cancel();
      onFileLoading?.call(FilePickerStatus.done);
    }
  }

  /// Opens a dialog where the user can select files and directories at the
  /// same time, and returns their absolute paths, or an empty list if the
  /// user cancelled.
  ///
  /// The [dialogTitle], if provided, is used as the title of the dialog on
  /// macOS. The [initialDirectory], if provided, is where the dialog opens.
  /// The [allowedExtensions], if provided, restrict which files can be
  /// selected. Directories can always be selected.
  ///
  /// Reach it through the platform instance:
  ///
  /// ```dart
  /// if (FilePickerPlatform.instance case final FilePickerDarwin darwin) {
  ///   final paths = await darwin.pickFileAndDirectoryPaths();
  /// }
  /// ```
  ///
  /// Throws a `PlatformException` if the pick fails.
  Future<List<String>> pickFileAndDirectoryPaths({
    String? dialogTitle,
    String? initialDirectory,
    List<String>? allowedExtensions,
  }) async {
    final List<String>? result = await methodChannel
        .invokeListMethod<String>('pickFileAndDirectoryPaths', {
          'viewId': ?viewId,
          'dialogTitle': dialogTitle,
          'initialDirectory': initialDirectory,
          'allowedExtensions': allowedExtensions,
        });
    return result ?? [];
  }

  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    String? initialDirectory,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    // A failure is thrown as a PlatformException, so the app can tell it
    // apart from a cancel, which completes with null (#2286).
    return methodChannel.invokeMethod<String>('dir', {
      'viewId': ?viewId,
      'dialogTitle': dialogTitle,
      'initialDirectory': initialDirectory,
      'acceptLabel': darwinOptions.acceptLabel,
    });
  }

  @override
  Future<void> clearTemporaryFiles() async {
    await methodChannel.invokeMethod<void>('clear');
  }

  /// Skips the macOS App Sandbox entitlement checks performed before showing a dialog.
  ///
  /// Only relevant for non-sandboxed macOS apps, which do not declare the
  /// `com.apple.security.files.user-selected.read-only`/`read-write` entitlements
  /// and would otherwise be incorrectly blocked by those checks. Call this before
  /// any other file picking method.
  ///
  /// This method does nothing on iOS.
  ///
  /// Note: skipping entitlement checks may lead to unexpected behavior if the
  /// app is actually sandboxed. Use with caution.
  ///
  /// ```dart
  /// if (FilePickerPlatform.instance case final FilePickerDarwin instance) {
  ///   await instance.skipEntitlementsChecks();
  /// }
  /// ```
  Future<void> skipEntitlementsChecks() async {
    // Only macOS performs App Sandbox entitlement checks, this is a no-op on iOS.
    if (defaultTargetPlatform != TargetPlatform.macOS) return;
    await methodChannel.invokeMethod<void>('skipEntitlementsChecks');
  }

  /// Calls the native save dialog. iOS exports the file itself, so it takes
  /// the [bytes]. macOS only returns the chosen path and never takes the [bytes].
  Future<String?> _showSaveDialog({
    required String fileName,
    required String mimeType,
    String? initialDirectory,
    required DarwinOptions darwinOptions,
    Uint8List? bytes,
  }) {
    final bool isMacOS = defaultTargetPlatform == TargetPlatform.macOS;
    // Only the macOS panel can limit the file types.
    final List<String>? extensions = isMacOS
        ? darwinOptions.saveExtensions
        : null;
    return methodChannel.invokeMethod<String>("save", {
      'viewId': ?viewId,
      "fileName": fileName,
      "fileType": mimeType,
      "initialDirectory": initialDirectory,
      "acceptLabel": darwinOptions.acceptLabel,
      if (extensions != null) ...{
        "allowedExtensions": extensions,
        "enforceExtension": darwinOptions.enforceSaveExtension,
      },
      "bytes": ?(isMacOS ? null : bytes),
    });
  }

  /// Only macOS can write a file from a stream for now.
  @override
  bool get supportsSaveFileFromStream =>
      defaultTargetPlatform == TargetPlatform.macOS;

  @override
  Future<Uri?> saveFileFromStream({
    required String fileName,
    required Stream<Uint8List> data,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    void Function(FilePickerStatus status)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    if (!supportsSaveFileFromStream) {
      throw UnsupportedError(
        'saveFileFromStream() is not supported on this platform.',
      );
    }
    onFileSaving?.call(FilePickerStatus.picking);
    try {
      final path = await _showSaveDialog(
        fileName: fileName,
        mimeType: mimeType,
        initialDirectory: initialDirectory,
        darwinOptions: darwinOptions,
      );
      if (path == null) return null;
      await writeStreamToFile(File(path), data);
      return Uri.file(path);
    } finally {
      onFileSaving?.call(FilePickerStatus.done);
    }
  }

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    void Function(FilePickerStatus status)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    // On macOS, NSSavePanel only returns the destination path; the plugin
    // writes the bytes to that path itself, mirroring how the Windows and
    // Linux implementations handle saveFile. On iOS, the native side needs
    // the bytes upfront to write a temp file before exporting it through
    // UIDocumentPickerViewController.
    StreamSubscription<Object?>? eventSubscription;

    try {
      if (onFileSaving != null) {
        onFileSaving(FilePickerStatus.picking);
        eventSubscription = _statusEvents.listen(
          (data) {
            if (data is! bool) return;
            onFileSaving(
              data ? FilePickerStatus.picking : FilePickerStatus.done,
            );
          },
          // A status update that fails is not worth failing the call over,
          // and throwing here only surfaced as an uncaught error.
          onError: (_) {},
        );
      }

      final String? savedPath = await _showSaveDialog(
        fileName: fileName,
        mimeType: mimeType,
        initialDirectory: initialDirectory,
        darwinOptions: darwinOptions,
        bytes: bytes,
      );

      if (savedPath != null && defaultTargetPlatform == TargetPlatform.macOS) {
        await File(savedPath).writeAsBytes(bytes);
      }

      if (savedPath == null) return null;
      return Uri.file(savedPath);
    } finally {
      // Also when saving fails, so the app does not stay in the picking state.
      await eventSubscription?.cancel();
      onFileSaving?.call(FilePickerStatus.done);
    }
  }
}
