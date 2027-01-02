import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'file_picker_linux_options.dart';
import 'filters.dart';
import 'linux_platform_file.dart';
import 'package:file_picker_platform_interface/internal.dart';
import 'xdp_filechooser.dart';
import 'xdp_request.dart';

/// An implementation of [FilePickerPlatform] for Linux using XDG Desktop Portal.
class FilePickerLinux extends FilePickerPlatform {
  /// Registers this class as the default instance of [FilePickerPlatform].
  static void registerWith() {
    FilePickerPlatform.instance = FilePickerLinux();
  }

  static const String destination = 'org.freedesktop.portal.Desktop';
  static int _nextRequestToken = 0;

  DBusClient? _client;
  OrgFreedesktopPortalFileChooser? _xdpChooser;

  FilePickerLinux({
    DBusClient? client,
    OrgFreedesktopPortalFileChooser? xdpChooser,
  }) : _client = client,
       _xdpChooser = xdpChooser;

  /// Gets the [DBusClient] instance, lazy-initializing it if needed.
  DBusClient get client => _client ??= DBusClient.session();

  /// Gets the [OrgFreedesktopPortalFileChooser] instance.
  OrgFreedesktopPortalFileChooser get xdpChooser =>
      _xdpChooser ??= OrgFreedesktopPortalFileChooser(
        client,
        destination,
        path: DBusObjectPath("/org/freedesktop/portal/desktop"),
      );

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
    LinuxOptions linuxOptions = const FilePickerLinuxOptions(),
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
      linuxOptions: linuxOptions,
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
    LinuxOptions linuxOptions = const FilePickerLinuxOptions(),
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
      linuxOptions: linuxOptions,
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
    LinuxOptions linuxOptions = const FilePickerLinuxOptions(),
  }) async {
    final options = resolveOptions(linuxOptions);

    final replyPath = await xdpChooser.callOpenFile(
      formatParentWindow(options.parentWindow),
      dialogTitle ?? "flutter picker",
      openFileOptions(
        options,
        allowMultiple: allowMultiple,
        filter: Filter(type, allowedExtensions),
        initialDirectory: initialDirectory,
      ),
    );

    final paths = await _awaitPaths(replyPath) ?? [];
    return [for (final path in paths) LinuxPlatformFile.fromPath(path)];
  }

  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    String? initialDirectory,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const FilePickerLinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    final options = resolveOptions(linuxOptions);

    final replyPath = await xdpChooser.callOpenFile(
      formatParentWindow(options.parentWindow),
      dialogTitle ?? "flutter picker",
      directoryOptions(options, initialDirectory: initialDirectory),
    );

    return (await _awaitPaths(replyPath))?.firstOrNull;
  }

  /// Shows the save dialog and returns the chosen path, or `null` if the user
  /// canceled it.
  @visibleForTesting
  Future<String?> showSaveDialog({
    required String fileName,
    String? dialogTitle,
    String? initialDirectory,
    required LinuxOptions linuxOptions,
  }) async {
    final options = resolveOptions(linuxOptions);
    final extensions = options.saveExtensions;

    final replyPath = await xdpChooser.callSaveFile(
      formatParentWindow(options.parentWindow),
      dialogTitle ?? "flutter picker",
      saveFileOptions(
        options,
        fileName: fileName,
        initialDirectory: initialDirectory,
        filter: Filter(
          extensions?.isNotEmpty ?? false ? FileType.custom : FileType.any,
          extensions,
        ),
      ),
    );

    return (await _awaitPaths(replyPath))?.firstOrNull;
  }

  @override
  bool get supportsSaveFileFromStream => true;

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
    LinuxOptions linuxOptions = const FilePickerLinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    onFileSaving?.call(FilePickerStatus.picking);
    try {
      final path = await showSaveDialog(
        fileName: fileName,
        dialogTitle: dialogTitle,
        initialDirectory: initialDirectory,
        linuxOptions: linuxOptions,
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
    LinuxOptions linuxOptions = const FilePickerLinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    final savedFilePath = await showSaveDialog(
      fileName: fileName,
      dialogTitle: dialogTitle,
      initialDirectory: initialDirectory,
      linuxOptions: linuxOptions,
    );

    if (savedFilePath != null) {
      final file = File(savedFilePath);
      await file.writeAsBytes(bytes);
      return Uri.file(savedFilePath);
    }

    return null;
  }

  /// Waits for the portal's response to the request at [replyPath] and
  /// returns the chosen paths, or `null` if the user cancelled.
  ///
  /// Throws a [PlatformException] if the request failed.
  Future<List<String>?> _awaitPaths(DBusObjectPath replyPath) async {
    final request = OrgFreedesktopPortalRequest(
      client,
      destination,
      path: replyPath,
    );
    await for (final response in request.response) {
      return pathsFromResponse(response.response, response.results);
    }
    return null;
  }

  /// The options every portal request shares.
  static Map<String, DBusValue> _requestOptions(
    FilePickerLinuxOptions options,
    String? initialDirectory,
  ) {
    return {
      'handle_token': DBusString('flutter_picker_${_nextRequestToken++}'),
      'modal': DBusBoolean(options.lockParentWindow),
      if (initialDirectory != null)
        // The portal expects a null terminated byte string.
        'current_folder': DBusArray.byte(
          Uint8List.fromList([...utf8.encode(initialDirectory), 0]),
        ),
    };
  }

  /// The portal options to pick files with.
  @visibleForTesting
  static Map<String, DBusValue> openFileOptions(
    FilePickerLinuxOptions options, {
    required bool allowMultiple,
    required Filter filter,
    String? initialDirectory,
  }) {
    return {
      ..._requestOptions(options, initialDirectory),
      'multiple': DBusBoolean(allowMultiple),
      'filters': filter.toDBusArray(),
      if (options.acceptLabel case final acceptLabel?)
        'accept_label': DBusString(acceptLabel),
    };
  }

  /// The portal options to pick a directory with.
  @visibleForTesting
  static Map<String, DBusValue> directoryOptions(
    FilePickerLinuxOptions options, {
    String? initialDirectory,
  }) {
    return {
      ..._requestOptions(options, initialDirectory),
      'directory': DBusBoolean(true),
    };
  }

  /// The portal options to save [fileName] with.
  @visibleForTesting
  static Map<String, DBusValue> saveFileOptions(
    FilePickerLinuxOptions options, {
    required String fileName,
    String? initialDirectory,
    Filter? filter,
  }) {
    return {
      ..._requestOptions(options, initialDirectory),
      'current_name': DBusString(fileName),
      if (filter != null && filter.info.isNotEmpty)
        'filters': filter.toDBusArray(),
    };
  }

  /// Get the file paths from a DBus response.
  ///
  /// Returns the paths when the user made a choice (0), or null when the
  /// user cancelled (1).
  ///
  /// Throws a [PlatformException] with the `portal_error` code for any other
  /// status, such as 2 when the request ended in some other way, so a failure
  /// is never mistaken for a cancel (#2286).
  @visibleForTesting
  static List<String>? pathsFromResponse(
    int status,
    Map<String, DBusValue> results,
  ) {
    switch (status) {
      case 0:
        break;
      case 1:
        return null;
      default:
        throw PlatformException(
          code: 'portal_error',
          message:
              'The file chooser portal ended the request with status '
              '$status.',
        );
    }
    return results['uris']
            ?.asArray()
            .map((uri) => Uri.parse(uri.asString()).toFilePath())
            .toList() ??
        [];
  }

  /// Narrows [linuxOptions] to the Linux specific type the portal calls need.
  ///
  /// Callers may pass either a plain [LinuxOptions] or a
  /// [FilePickerLinuxOptions]. Only the latter carries `parentWindow`, but
  /// everything the supertype defines has to survive the narrowing, otherwise
  /// options set by the caller are silently dropped on the way to the portal.
  @visibleForTesting
  static FilePickerLinuxOptions resolveOptions(LinuxOptions linuxOptions) {
    return switch (linuxOptions) {
      FilePickerLinuxOptions opts => opts,
      _ => FilePickerLinuxOptions(
        acceptLabel: linuxOptions.acceptLabel,
        saveExtensions: linuxOptions.saveExtensions,
        lockParentWindow: linuxOptions.lockParentWindow,
      ),
    };
  }

  /// The `parent_window` identifier for [parentWindow], accepting an X11
  /// window id in hex or decimal, or an already prefixed `x11:` or
  /// `wayland:` handle.
  @visibleForTesting
  static String formatParentWindow(String? parentWindow) {
    if (parentWindow == null || parentWindow.trim().isEmpty) {
      return '';
    }
    final trimmed = parentWindow.trim();
    if (trimmed.startsWith('x11:') || trimmed.startsWith('wayland:')) {
      return trimmed;
    }
    if (trimmed.startsWith('0x')) {
      return 'x11:$trimmed';
    }
    final intVal = int.tryParse(trimmed);
    if (intVal != null) {
      return 'x11:0x${intVal.toRadixString(16)}';
    }
    return trimmed;
  }
}
