import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'enums/file_picker_status.dart';
import 'enums/file_type.dart';
import 'file_picker_options/android_options.dart';
import 'file_picker_options/darwin_options.dart';
import 'file_picker_options/linux_options.dart';
import 'file_picker_options/web_options.dart';
import 'file_picker_options/windows_options.dart';
import 'platform_file.dart';

/// The interface that implementations of file_picker must implement.
abstract class FilePickerPlatform extends PlatformInterface {
  FilePickerPlatform() : super(token: _token);

  static final Object _token = Object();

  static FilePickerPlatform _instance = _UnsupportedFilePicker();

  /// The implementation in use.
  ///
  /// Each platform package registers its own. Where none is registered,
  /// every method throws an [UnimplementedError].
  static FilePickerPlatform get instance => _instance;

  static set instance(FilePickerPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  /// Pick a single file using the native file picker.
  ///
  /// The [dialogTitle], if provided, will be used as the title for the picker dialog.
  /// The [initialDirectory], if provided, will be used as the initial directory path for the picker.
  /// The [type] parameter specifies the type of file to be picked and defaults to [FileType.any].
  /// The [allowedExtensions] parameter, if provided, restricts selection to specified file extensions
  /// when [type] is set to [FileType.custom].
  /// The [onFileLoading] callback, if provided, is triggered when the picker changes status.
  /// Only Android, iOS, macOS and web report it. Linux and Windows never call it.
  /// The [compressionQuality] parameter, from 1 to 100, recompresses the picked images on Android and iOS.
  /// Videos and other files are never changed, and macOS, Linux, Windows and web ignore it.
  /// With 0, the default, images are returned as they are.
  /// The [darwinOptions] parameter configures iOS photo-library asset representation.
  ///
  /// The [androidOptions], [darwinOptions], [windowsOptions], [linuxOptions], and [webOptions] parameters
  /// allow platform-specific configurations for the file picker.
  ///
  /// Returns a [PlatformFile] object containing the selected file, or `null` if the user canceled the operation.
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
  }) {
    throw UnimplementedError('pickFile() has not been implemented.');
  }

  /// Pick multiple files using the native file picker.
  ///
  /// The [dialogTitle], if provided, will be used as the title for the picker dialog.
  /// The [initialDirectory], if provided, will be used as the initial directory path for the picker.
  /// The [type] parameter specifies the type of files to be picked and defaults to [FileType.any].
  /// The [allowedExtensions] parameter, if provided, restricts selection to specified file extensions
  /// when [type] is set to [FileType.custom].
  /// The [onFileLoading] callback, if provided, is triggered when the picker changes status.
  /// Only Android, iOS, macOS and web report it. Linux and Windows never call it.
  /// The [compressionQuality] parameter, from 1 to 100, recompresses the picked images on Android and iOS.
  /// Videos and other files are never changed, and macOS, Linux, Windows and web ignore it.
  /// With 0, the default, images are returned as they are.
  /// The [darwinOptions] parameter configures iOS photo-library asset representation.
  ///
  /// The [androidOptions], [darwinOptions], [windowsOptions], [linuxOptions], and [webOptions] parameters
  /// allow platform-specific configurations for the file picker.
  ///
  /// Returns a list of [PlatformFile] objects containing the selected files, or an empty list if the user canceled the operation.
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
  }) {
    throw UnimplementedError('pickFiles() has not been implemented.');
  }

  /// Pick a single directory using the native file picker.
  ///
  /// The [dialogTitle], if provided, will be used as the title for the directory picker dialog.
  /// The [initialDirectory], if provided, will be used as the initial directory path for the directory picker.
  ///
  /// The [androidOptions], [darwinOptions], [windowsOptions], [linuxOptions], and [webOptions] parameters
  /// allow platform-specific configurations for the directory picker.
  ///
  /// Returns the [Uri] of the selected directory, or `null` if the user canceled the operation.
  ///
  /// The default implementation calls [getDirectoryPath] and turns its path
  /// into a `file` [Uri], so implementations that do not override it keep
  /// working. An implementation overrides it when another URI describes the
  /// directory better. Android returns the `content://` tree URI, which is
  /// what the app can read through the Storage Access Framework.
  Future<Uri?> pickDirectory({
    String? dialogTitle,
    String? initialDirectory,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    final path = await getDirectoryPath(
      dialogTitle: dialogTitle,
      initialDirectory: initialDirectory,
      androidOptions: androidOptions,
      darwinOptions: darwinOptions,
      windowsOptions: windowsOptions,
      linuxOptions: linuxOptions,
      webOptions: webOptions,
    );
    if (path == null) {
      return null;
    }
    return Uri.directory(
      path,
      windows: defaultTargetPlatform == TargetPlatform.windows,
    );
  }

  /// Pick a single directory using the native file picker.
  ///
  /// The [dialogTitle], if provided, will be used as the title for the directory picker dialog.
  /// The [initialDirectory], if provided, will be used as the initial directory path for the directory picker.
  ///
  /// The [androidOptions], [windowsOptions], [linuxOptions], and [webOptions] parameters
  /// allow platform-specific configurations for the directory picker.
  ///
  /// Returns the absolute path of the selected directory, or `null` if the user canceled the operation.
  ///
  /// Prefer [pickDirectory], which returns a [Uri]. On Android a path is
  /// often not readable by the app, while the `content://` URI is.
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    String? initialDirectory,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    throw UnimplementedError('getDirectoryPath() has not been implemented.');
  }

  /// Asks the underlying platform to remove any temporary files created by this plugin.
  ///
  /// Default implementation is a no-op for platforms that do not create temporary files.
  Future<void> clearTemporaryFiles() async {}

  /// Save the given [bytes] to a file with the given [fileName], using the native save file dialog.
  ///
  /// The [fileName] parameter specifies the default file name for saving (e.g. `myFile.txt`).
  /// The [bytes] parameter contains the raw byte data to write.
  /// The [mimeType] parameter specifies the MIME type of the file (e.g. `application/pdf`).
  /// The [dialogTitle], if provided, will be used as the title for the save file dialog.
  /// The [initialDirectory], if provided, will be used as the initial directory path for the save file dialog.
  /// The [allowedExtensions], if provided, limit the file types the save dialog accepts, without
  /// a leading dot (e.g. `['jpg', 'png']`). Implementations that cannot limit the dialog ignore it.
  /// macOS and Windows also force one of them when the user types another extension.
  /// The [onFileSaving] callback, if provided, is triggered when the save dialog changes status.
  /// Only Android, iOS and macOS report it. Linux, Windows and web never call it.
  ///
  /// The [darwinOptions], [windowsOptions], [linuxOptions], and [webOptions] parameters
  /// allow platform-specific configurations for the save file dialog.
  ///
  /// Returns the [Uri] of the saved file, or `null` if the user canceled the operation.
  /// Depending on the platform, the [Uri.scheme] may be `file`, `content`, `http(s)`, `data` or `blob`.
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    @Deprecated(
      'Use saveExtensions in DarwinOptions, WindowsOptions and LinuxOptions instead. '
      'This parameter will be removed in v5.0.0.',
    )
    List<String>? allowedExtensions,
    void Function(FilePickerStatus status)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    throw UnimplementedError('saveFile() has not been implemented.');
  }

  /// Whether [saveFileFromStream] is supported on this platform.
  bool get supportsSaveFileFromStream => false;

  /// Saves the chunks of [data] to a file with the given [fileName], using the
  /// native save file dialog.
  ///
  /// This method is preferred over [saveFile], since it avoids loading an entire
  /// file into memory. The chunks are written one at a time, and the next one is
  /// only requested once the previous one is written.
  ///
  /// The [fileName] parameter specifies the default file name for saving (e.g. `myFile.txt`).
  /// It should include the file extension, since there are no bytes to detect it from.
  /// The [data] parameter provides the chunks of raw byte data to write.
  /// The [mimeType] parameter specifies the MIME type of the file (e.g. `application/pdf`).
  /// The [dialogTitle], if provided, will be used as the title for the save file dialog.
  /// The [initialDirectory], if provided, will be used as the initial directory path for the save file dialog.
  /// The [onFileSaving] callback, if provided, is triggered when the save dialog changes status.
  /// Only Android reports it for now.
  ///
  /// The [darwinOptions], [windowsOptions], [linuxOptions], and [webOptions] parameters
  /// allow platform-specific configurations for the save file dialog.
  ///
  /// Returns the [Uri] of the saved file, or `null` if the user canceled the operation.
  /// If [data] throws or the file cannot be written, the temporary file is
  /// removed if the platform allows it, and the error is thrown.
  ///
  /// Throws an [UnsupportedError] if [supportsSaveFileFromStream] is `false`.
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
    throw UnsupportedError(
      'saveFileFromStream() is not supported on this platform, '
      'check supportsSaveFileFromStream first.',
    );
  }
}

/// The instance used where no platform package registered an
/// implementation. It overrides nothing, so every method throws an
/// [UnimplementedError].
class _UnsupportedFilePicker extends FilePickerPlatform {}
