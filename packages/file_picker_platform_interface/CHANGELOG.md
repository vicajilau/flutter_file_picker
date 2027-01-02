## 5.0.0

- **BREAKING CHANGE**: Removed the `allowedExtensions` parameter of `saveFile()`, deprecated in 13.x. Implementations must drop it from `saveFile()`; the extensions come from the platform options. [#2373](https://github.com/vicajilau/flutter_file_picker/issues/2373)
- **BREAKING CHANGE**: `getDirectoryPath()` now takes a `darwinOptions` parameter. Implementations must add it to their overrides. [#1861](https://github.com/vicajilau/flutter_file_picker/issues/1861)
- **BREAKING CHANGE**: Removed `FilePickerPlatform.skipEntitlementsChecks()`. It is now only on `FilePickerDarwin`. [#2246](https://github.com/vicajilau/flutter_file_picker/pull/2246)
- **BREAKING CHANGE**: Removed `MethodChannelFilePicker`, `FilePickerSaveUtils` and `IllegalCharacterInFileNameException`. Nothing in the plugin used them: `MethodChannelFilePicker` implemented no method, and no platform threw the exception. [#2224](https://github.com/vicajilau/flutter_file_picker/issues/2224)
- `onFileLoading` and `onFileSaving` are now typed as `void Function(FilePickerStatus status)?`. They had no return type before. Existing overrides and callers keep compiling. [#2224](https://github.com/vicajilau/flutter_file_picker/issues/2224)
- **BREAKING CHANGE**: Migrated to `cross_file` 0.4.0. `PlatformFile.xFile` now returns the new `XFile` API. Requires Flutter 3.41 and Dart 3.11. [#2224](https://github.com/vicajilau/flutter_file_picker/issues/2224)
- Documented what `compressionQuality` does: it recompresses images on Android and iOS, never videos, and the other platforms ignore it. [#2224](https://github.com/vicajilau/flutter_file_picker/issues/2224)
- `pickDirectory()`, added in 4.3.0, also takes `darwinOptions` and passes it on to `getDirectoryPath()`. [#2224](https://github.com/vicajilau/flutter_file_picker/issues/2224)
- **BREAKING CHANGE**: Removed `FilePickerPlatform.pickFileAndDirectoryPaths()`. It is now only on `FilePickerDarwin`. [#2224](https://github.com/vicajilau/flutter_file_picker/issues/2224)

## 4.6.1

- Documented what happens to a new and to a replaced file when `saveFileFromStream()` fails. [#2368](https://github.com/vicajilau/flutter_file_picker/issues/2368)

## 4.6.0

- Added `package:file_picker_platform_interface/internal.dart`, with the code the desktop platform packages share to write `saveFileFromStream()` data. It is not part of the public API.

## 4.5.0

- Added a `darwinOptions` parameter to `saveFile()` and `saveFileFromStream()`. Implementations must add it to their overrides. [#2373](https://github.com/vicajilau/flutter_file_picker/issues/2373)
- Added `saveExtensions` and `enforceSaveExtension` to `DarwinOptions` and `WindowsOptions`, and `saveExtensions` to `LinuxOptions`. [#2373](https://github.com/vicajilau/flutter_file_picker/issues/2373)
- Deprecated the `allowedExtensions` parameter of `saveFile()`, in favor of `saveExtensions`. [#2373](https://github.com/vicajilau/flutter_file_picker/issues/2373)

## 4.4.0

- Added `WindowsOptions.addToRecent`, `false` by default. It sets whether the picked files and folders are added to the Windows recent documents list.
- `saveFile()` takes `allowedExtensions` again. Implementations must add it to their overrides, and may ignore it. [#2369](https://github.com/vicajilau/flutter_file_picker/issues/2369)
- Added `FilePickerPlatform.saveFileFromStream()`, which saves a `Stream<Uint8List>` chunk by chunk. 
- Added `supportsSaveFileFromStream` to indicate whether `FilePickerPlatform.saveFileFromStream()` is supported.

## 4.3.0

- Added `FilePickerPlatform.pickDirectory()`, which returns the `Uri` of the picked directory. By default it calls `getDirectoryPath()` and turns the path into a `file` URI, so existing implementations keep working.

## 4.2.0

- Added `DarwinOptions.copyMedia`, `true` by default. [#2245](https://github.com/vicajilau/flutter_file_picker/issues/2245)

## 4.1.0

- Added `DarwinOptions.orderedSelection`, `true` by default. Set it to `false` to restore swipe to select in the iOS photo library picker. [#2241](https://github.com/vicajilau/flutter_file_picker/issues/2241)

## 4.0.0

- **BREAKING CHANGE**: `PlatformFile.length()` now returns `Future<int?>` instead of `Future<int>`, matching `lengthSync()`. `null` means the length could not be determined (e.g. a failed disk read), distinct from a genuinely empty file, which still returns `0`. Previously both cases returned `0`, with no way to tell them apart. [#2197](https://github.com/vicajilau/flutter_file_picker/issues/2197)

## 3.4.0

- Added `acceptLabel` to `WindowsOptions` and `DarwinOptions`, letting callers set the confirm button text of the file dialog. On Windows it applies to `pickFile()`, `pickFiles()`, `getDirectoryPath()`, and `saveFile()`; on macOS only to `pickFile()`/`pickFiles()` (`getDirectoryPath()`/`saveFile()` do not accept `DarwinOptions`). Has no effect on iOS, Android or Web. [#1861](https://github.com/vicajilau/flutter_file_picker/issues/1861)

## 3.3.0

- Added `PlatformFile.lengthSync()`, a nullable `int` returning the file's length in bytes as provided by the underlying file picker result, or `null` when it did not report one. Named to pair with the existing `length()`, the same way `dart:io`'s `File` does.

## 3.2.0

- Added `FilePickerPlatform.skipEntitlementsChecks()`, a no-op default hook that platform implementations can override. Lets `file_picker` dispatch through the platform interface instead of importing `file_picker_darwin` directly, which kept the facade package from being wasm compatible.
- Added `DarwinOptions` and `DarwinAssetRepresentationMode`, letting callers request a specific asset representation (`current` or `compatible`) for media selected from the iOS photo library, instead of always using the system default (`automatic`). Restores functionality that was available before the Darwin implementation was rewritten (previously exposed as a way to disable compression), useful to avoid expensive transcoding for large HEVC, HDR, or slow-motion videos.

## 3.1.0

- Added `PlatformFile.extension`, restoring the pre-12.0 convenience getter that was dropped during the federated rewrite. Returns the file extension of `name` without the leading dot, or `null` if there is none.

## 3.0.1

- Improved package description, added example, and added missing API documentation.

## 3.0.0

* Unified platform interface release for federated `file_picker` architecture.

## 2.0.0

* Deprecates interface in favor of standalone `file_picker` for all platforms.

## 1.3.1

* Removes `allowCompression` from interface as it should only be used from `file_picker` (Android & iOS).

## 1.3.0

* Adds `allowCompression` parameter.

## 1.2.0

* Adds `FilePickerStatus`.

## 1.1.0

* Implements `getDirectoryPath()`.

## 1.0.0

* Implements `getFiles()`.

## 0.0.3

* Removes `getFilePath()`.

## 0.0.2

* Updates methods from File Picker interface.

## 0.0.1

* Added File Picker platform interface.
