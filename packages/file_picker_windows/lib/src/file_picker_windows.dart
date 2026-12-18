import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:win32/win32.dart';

import 'file_picker_windows_options.dart';
import 'open_save_file_args.dart';
import 'package:file_picker_platform_interface/internal.dart';
import 'windows_platform_file.dart';

/// Flags every picker dialog sets on top of its own: file-system items only,
/// no change of the process working directory, and, unless [addToRecent], no
/// entry in the Windows recent-documents list. Without
/// [FOS_DONTADDTORECENT] Windows records every picked file under the process
/// AppUserModelID, so imported and exported files show up in the app's
/// taskbar Jump List.
int _commonDialogOptions(bool addToRecent) =>
    FOS_FORCEFILESYSTEM |
    FOS_NOCHANGEDIR |
    (addToRecent ? 0 : FOS_DONTADDTORECENT);

/// The options of the folder dialog, given the dialog's [defaults].
@visibleForTesting
int folderDialogOptions(int defaults, {required bool addToRecent}) =>
    defaults | FOS_PICKFOLDERS | _commonDialogOptions(addToRecent);

/// The options of the open-file dialog, given the dialog's [defaults].
@visibleForTesting
int openDialogOptions(
  int defaults, {
  required bool allowMultiple,
  required bool addToRecent,
}) =>
    defaults |
    FOS_FILEMUSTEXIST |
    _commonDialogOptions(addToRecent) |
    (allowMultiple ? FOS_ALLOWMULTISELECT : 0);

/// The options of the save-file dialog, given the dialog's [defaults].
@visibleForTesting
int saveDialogOptions(
  int defaults, {
  required bool confirmOverwrite,
  required bool addToRecent,
}) =>
    defaults |
    _commonDialogOptions(addToRecent) |
    (confirmOverwrite ? FOS_OVERWRITEPROMPT : 0);

/// An implementation of [FilePickerPlatform] for Windows.
class FilePickerWindows extends FilePickerPlatform {
  /// Registers this class as the default instance of [FilePickerPlatform].
  static void registerWith() {
    FilePickerPlatform.instance = FilePickerWindows();
  }

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const FilePickerWindowsOptions(),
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
      windowsOptions: windowsOptions,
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
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const FilePickerWindowsOptions(),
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
      windowsOptions: windowsOptions,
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
    WindowsOptions windowsOptions = const FilePickerWindowsOptions(),
  }) async {
    final resolved = _resolveWindowsOptions(windowsOptions);

    final fileNames =
        await compute(
          _callPickFiles,
          OpenSaveFileArgs(
            dialogTitle: dialogTitle,
            initialDirectory: initialDirectory,
            type: type,
            allowedExtensions: allowedExtensions,
            allowMultiple: allowMultiple,
            lockParentWindow: resolved.lockParentWindow,
            parentWindowHandle: resolved.parentWindowHandle,
            acceptLabel: resolved.acceptLabel,
            addToRecent: resolved.addToRecent,
          ),
        ) ??
        <String>[];
    if (fileNames.isEmpty) {
      return [];
    }

    return [for (final path in fileNames) WindowsPlatformFile.fromPath(path)];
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
    return [for (final file in files) file.uri.toFilePath(windows: true)];
  }

  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    String? initialDirectory,
    AndroidOptions androidOptions = const AndroidOptions(),
    WindowsOptions windowsOptions = const FilePickerWindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    final resolved = _resolveWindowsOptions(windowsOptions);

    return compute(_getDirectoryPathIsolate, {
      'dialogTitle': dialogTitle,
      'initialDirectory': initialDirectory,
      'lockParentWindow': resolved.lockParentWindow,
      'parentWindowHandle': resolved.parentWindowHandle,
      'acceptLabel': resolved.acceptLabel,
      'addToRecent': resolved.addToRecent,
    });
  }

  /// Runs [IFileOpenDialog] inside a separate isolate to prompt for a directory path.
  static String? _getDirectoryPathIsolate(Map<String, Object?> args) {
    String? dialogTitle = args['dialogTitle'] as String?;
    String? initialDirectory = args['initialDirectory'] as String?;
    bool lockParentWindow = args['lockParentWindow'] as bool? ?? false;
    int? parentWindowHandle = args['parentWindowHandle'] as int?;
    String? acceptLabel = args['acceptLabel'] as String?;
    bool addToRecent = args['addToRecent'] as bool? ?? false;

    final hr = CoInitializeEx(
      COINIT_APARTMENTTHREADED | COINIT_DISABLE_OLE1DDE,
    );

    if (hr.isError) {
      throw WindowsException(hr);
    }

    try {
      return using((arena) {
        final fileDialog = arena.com<IFileOpenDialog>(FileOpenDialog);

        final options = folderDialogOptions(
          fileDialog.getOptions(),
          addToRecent: addToRecent,
        );
        fileDialog.setOptions(FILEOPENDIALOGOPTIONS(options));

        fileDialog.setTitle(arena.pcwstr(dialogTitle ?? 'Select Folder'));
        if (acceptLabel != null && acceptLabel.isNotEmpty) {
          fileDialog.setOkButtonLabel(arena.pcwstr(acceptLabel));
        }

        if (initialDirectory != null && initialDirectory.isNotEmpty) {
          final item = arena.adopt(
            SHCreateItemFromParsingName<IShellItem>(
              arena.pcwstr(initialDirectory),
              null,
            ),
          );
          fileDialog.setFolder(item);
        }

        try {
          HWND? parentHwnd;
          if (lockParentWindow) {
            parentHwnd = parentWindowHandle != null
                ? Pointer.fromAddress(parentWindowHandle) as HWND
                : GetForegroundWindow();
          }
          fileDialog.show(parentHwnd);
        } on WindowsException catch (e) {
          if (e.hr == HRESULT_FROM_WIN32(ERROR_CANCELLED)) {
            return null;
          }
          rethrow;
        }

        final selectedItem = fileDialog.getResult();
        if (selectedItem == null) {
          return null;
        }

        final item = arena.adopt(selectedItem);
        final pathPtr = item.getDisplayName(SIGDN_FILESYSPATH);
        try {
          return pathPtr.toDartString();
        } finally {
          CoTaskMemFree(pathPtr);
        }
      });
    } finally {
      CoUninitialize();
    }
  }

  /// Shows the save dialog and returns the chosen path, or `null` if the user
  /// canceled it. Nothing is written.
  @visibleForTesting
  Future<String?> showSaveDialog({
    required String fileName,
    String? dialogTitle,
    String? initialDirectory,
    List<String>? allowedExtensions,
    required WindowsOptions windowsOptions,
  }) {
    final resolved = _resolveWindowsOptions(windowsOptions);
    final extensions = resolved.saveExtensions ?? allowedExtensions;

    return compute(
      _callSaveFile,
      OpenSaveFileArgs(
        defaultFileName: fileName,
        dialogTitle: dialogTitle,
        initialDirectory: initialDirectory,
        type: extensions?.isNotEmpty ?? false ? FileType.custom : FileType.any,
        allowedExtensions: extensions,
        enforceSaveExtension: resolved.enforceSaveExtension,
        lockParentWindow: resolved.lockParentWindow,
        confirmOverwrite: true,
        parentWindowHandle: resolved.parentWindowHandle,
        acceptLabel: resolved.acceptLabel,
        addToRecent: resolved.addToRecent,
      ),
    );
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
    Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const FilePickerWindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    onFileSaving?.call(FilePickerStatus.picking);
    try {
      final path = await showSaveDialog(
        fileName: fileName,
        dialogTitle: dialogTitle,
        initialDirectory: initialDirectory,
        windowsOptions: windowsOptions,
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
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const FilePickerWindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    final savedFilePath = await showSaveDialog(
      fileName: fileName,
      dialogTitle: dialogTitle,
      initialDirectory: initialDirectory,
      allowedExtensions: allowedExtensions,
      windowsOptions: windowsOptions,
    );
    if (savedFilePath != null) {
      final file = File(savedFilePath);
      await file.writeAsBytes(bytes);
      return Uri.file(savedFilePath);
    }

    return null;
  }

  /// Opens the [IFileOpenDialog] to select one or more files.
  List<String>? _pickFiles(OpenSaveFileArgs args) {
    final hr = CoInitializeEx(
      COINIT_APARTMENTTHREADED | COINIT_DISABLE_OLE1DDE,
    );

    if (hr.isError) {
      throw WindowsException(hr);
    }

    try {
      return using((arena) {
        final fileDialog = arena.com<IFileOpenDialog>(FileOpenDialog);

        final options = openDialogOptions(
          fileDialog.getOptions(),
          allowMultiple: args.allowMultiple,
          addToRecent: args.addToRecent,
        );
        fileDialog.setOptions(FILEOPENDIALOGOPTIONS(options));

        fileDialog.setTitle(arena.pcwstr(args.dialogTitle ?? 'Select File'));
        if (args.acceptLabel case final label? when label.isNotEmpty) {
          fileDialog.setOkButtonLabel(arena.pcwstr(label));
        }
        _setFileTypeFilters(
          arena,
          fileDialog,
          args.type,
          args.allowedExtensions,
        );

        if (args.initialDirectory case final initialDirectory?
            when initialDirectory.isNotEmpty) {
          final item = arena.adopt(
            SHCreateItemFromParsingName<IShellItem>(
              arena.pcwstr(initialDirectory),
              null,
            ),
          );
          fileDialog.setFolder(item);
        }

        try {
          fileDialog.show(_resolveParentHwnd(args));
        } on WindowsException catch (e) {
          if (e.hr == HRESULT_FROM_WIN32(ERROR_CANCELLED)) {
            return null;
          }
          rethrow;
        }

        final results = fileDialog.getResults();
        if (results == null) {
          return null;
        }

        final itemArray = arena.adopt(results);
        return [
          for (var i = 0; i < itemArray.getCount(); i++)
            if (itemArray.getItemAt(i) case final item?)
              _shellItemPath(arena.adopt(item)),
        ];
      });
    } finally {
      CoUninitialize();
    }
  }

  /// Opens the save-file dialog ([IFileSaveDialog]).
  String? _saveFile(OpenSaveFileArgs args) {
    final hr = CoInitializeEx(
      COINIT_APARTMENTTHREADED | COINIT_DISABLE_OLE1DDE,
    );

    if (hr.isError) {
      throw WindowsException(hr);
    }

    try {
      return using((arena) {
        final fileDialog = arena.com<IFileSaveDialog>(FileSaveDialog);

        var options = saveDialogOptions(
          fileDialog.getOptions(),
          confirmOverwrite: args.confirmOverwrite,
          addToRecent: args.addToRecent,
        );
        // Only the listed extensions can be saved, as on macOS.
        if (args.type == FileType.custom && args.enforceSaveExtension) {
          options |= FOS_STRICTFILETYPES;
        }
        fileDialog.setOptions(FILEOPENDIALOGOPTIONS(options));

        fileDialog.setTitle(arena.pcwstr(args.dialogTitle ?? 'Save File'));
        if (args.acceptLabel case final label? when label.isNotEmpty) {
          fileDialog.setOkButtonLabel(arena.pcwstr(label));
        }
        _setFileTypeFilters(
          arena,
          fileDialog,
          args.type,
          args.allowedExtensions,
        );

        if (args.initialDirectory case final initialDirectory?
            when initialDirectory.isNotEmpty) {
          final item = arena.adopt(
            SHCreateItemFromParsingName<IShellItem>(
              arena.pcwstr(initialDirectory),
              null,
            ),
          );
          fileDialog.setFolder(item);
        }

        if (args.defaultFileName case final defaultFileName?) {
          validateFileName(defaultFileName);
          fileDialog.setFileName(arena.pcwstr(defaultFileName));
        }

        // Without a default extension, Windows does not append one when the
        // user types a file name without one, producing extension-less files.
        if (resolveDefaultExtension(args) case final defaultExtension?) {
          fileDialog.setDefaultExtension(arena.pcwstr(defaultExtension));
        }

        try {
          fileDialog.show(_resolveParentHwnd(args));
        } on WindowsException catch (e) {
          if (e.hr == HRESULT_FROM_WIN32(ERROR_CANCELLED)) {
            return null;
          }
          rethrow;
        }

        final selectedItem = fileDialog.getResult();
        if (selectedItem == null) {
          return null;
        }

        return _shellItemPath(arena.adopt(selectedItem));
      });
    } finally {
      CoUninitialize();
    }
  }

  /// Validates that a file name does not contain reserved Win32 characters.
  void validateFileName(String fileName) {
    if (fileName.contains(RegExp(r'[<>:/\\|?*"]'))) {
      throw ArgumentError(
        'Reserved characters may not be used in file names. See: https://docs.microsoft.com/en-us/windows/win32/fileio/naming-a-file#naming-conventions',
      );
    }
  }

  /// Resolves the default extension (without a leading dot) that
  /// `IFileDialog.SetDefaultExtension` appends when the user types a file
  /// name without one.
  ///
  /// Prefers the first entry of [OpenSaveFileArgs.allowedExtensions], falling
  /// back to the extension of [OpenSaveFileArgs.defaultFileName].
  @visibleForTesting
  String? resolveDefaultExtension(OpenSaveFileArgs args) {
    return switch (args.allowedExtensions) {
      [final first, ...] => first,
      _ => switch (args.defaultFileName) {
        final name? when extension(name).length > 1 => extension(
          name,
        ).substring(1),
        _ => null,
      },
    };
  }

  /// Normalizes [windowsOptions] to a [FilePickerWindowsOptions], since
  /// callers construct the base [WindowsOptions] (the only publicly exported
  /// type) rather than the internal [FilePickerWindowsOptions] that also
  /// carries `parentWindowHandle`. Returned as-is when already a
  /// [FilePickerWindowsOptions]; otherwise its fields are copied over, with
  /// `parentWindowHandle` left `null`.
  static FilePickerWindowsOptions _resolveWindowsOptions(
    WindowsOptions windowsOptions,
  ) {
    return switch (windowsOptions) {
      FilePickerWindowsOptions opts => opts,
      _ => FilePickerWindowsOptions(
        lockParentWindow: windowsOptions.lockParentWindow,
        acceptLabel: windowsOptions.acceptLabel,
        addToRecent: windowsOptions.addToRecent,
        saveExtensions: windowsOptions.saveExtensions,
        enforceSaveExtension: windowsOptions.enforceSaveExtension,
      ),
    };
  }

  /// Resolves the owner [HWND] for a dialog based on
  /// [OpenSaveFileArgs.lockParentWindow] and [OpenSaveFileArgs.parentWindowHandle].
  static HWND? _resolveParentHwnd(OpenSaveFileArgs args) {
    if (!args.lockParentWindow) {
      return null;
    }
    return args.parentWindowHandle != null
        ? Pointer.fromAddress(args.parentWindowHandle!) as HWND
        : GetForegroundWindow();
  }

  /// Reads the absolute file system path of a resolved [IShellItem].
  static String _shellItemPath(IShellItem item) {
    final pathPtr = item.getDisplayName(SIGDN_FILESYSPATH);
    try {
      return pathPtr.toDartString();
    } finally {
      CoTaskMemFree(pathPtr);
    }
  }

  /// Builds and applies the `IFileDialog` file-type filter for [type] and
  /// [allowedExtensions].
  static void _setFileTypeFilters(
    Arena arena,
    IFileDialog fileDialog,
    FileType type,
    List<String>? allowedExtensions,
  ) {
    final filters = fileTypeFilterSpecs(type, allowedExtensions);
    final specs = arena<COMDLG_FILTERSPEC>(filters.length);
    for (var i = 0; i < filters.length; i++) {
      specs[i]
        ..pszName = arena.pwstr(filters[i].name)
        ..pszSpec = arena.pwstr(filters[i].pattern);
    }
    fileDialog.setFileTypes(filters.length, specs);
  }

  /// Converts a [FileType] enum and allowed extension list into `IFileDialog`
  /// filter specs (a display name paired with a `;`-separated glob pattern).
  @visibleForTesting
  static List<({String name, String pattern})> fileTypeFilterSpecs(
    FileType type,
    List<String>? allowedExtensions,
  ) {
    if (type == FileType.custom &&
        (allowedExtensions == null || allowedExtensions.isEmpty)) {
      throw ArgumentError(
        'If type is set to FileType.custom, allowedExtensions cannot be null or empty.',
      );
    }
    return switch (type) {
      FileType.any => const [(name: 'All Files (*.*)', pattern: '*.*')],
      FileType.audio => const [
        (
          name: 'Audio (*.aac,*.midi,*.mp3,*.ogg,*.wav,*.m4a)',
          pattern: '*.aac;*.midi;*.mp3;*.ogg;*.wav;*.m4a',
        ),
      ],
      FileType.custom => [
        (
          name: 'Files (*.${allowedExtensions!.join(',*.')})',
          pattern: '*.${allowedExtensions.join(';*.')}',
        ),
      ],
      FileType.image => const [
        (
          name: 'Images (*.bmp,*.gif,*.jpeg,*.jpg,*.png,*.webp)',
          pattern: '*.bmp;*.gif;*.jpeg;*.jpg;*.png;*.webp',
        ),
      ],
      // Windows displays only the active filter, so separate image/video
      // filters cannot show both kinds together.
      FileType.media => const [
        (
          name: 'Images and videos',
          pattern:
              '*.avi;*.bmp;*.flv;*.gif;*.jpeg;*.jpg;*.mkv;*.mov;'
              '*.mp4;*.mpeg;*.png;*.webm;*.webp;*.wmv',
        ),
      ],
      FileType.video => const [
        (
          name: 'Videos (*.avi,*.flv,*.mkv,*.mov,*.mp4,*.mpeg,*.webm,*.wmv)',
          pattern: '*.avi;*.flv;*.mkv;*.mov;*.mp4;*.mpeg;*.webm;*.wmv',
        ),
      ],
    };
  }

  /// Top-level isolate callback to invoke [_pickFiles].
  static List<String>? _callPickFiles(OpenSaveFileArgs args) {
    return FilePickerWindows()._pickFiles(args);
  }

  /// Top-level isolate callback to invoke [_saveFile].
  static String? _callSaveFile(OpenSaveFileArgs args) {
    return FilePickerWindows()._saveFile(args);
  }
}
