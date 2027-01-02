## 3.0.0

- **BREAKING CHANGE**: Migrated to `cross_file` 0.4.0. `PlatformFile.xFile` now returns the new `XFile` API. Requires Flutter 3.41 and Dart 3.11. [#2224](https://github.com/vicajilau/flutter_file_picker/issues/2224)
- **BREAKING CHANGE**: Removed the `allowedExtensions` parameter of `saveFile()`, deprecated in 13.x. Set `saveExtensions` in `darwinOptions`, `windowsOptions` or `linuxOptions` instead. [#2373](https://github.com/vicajilau/flutter_file_picker/issues/2373)
- **BREAKING CHANGE**: Removed the `bytes` parameter of `WindowsPlatformFile.fromPath()`. The plugin never passed it, and the file content is read on demand by `readAsBytes()` and `readAsByteStream()`. [#2224](https://github.com/vicajilau/flutter_file_picker/issues/2224)
- **BREAKING CHANGE**: `getDirectoryPath()` takes the new `darwinOptions` parameter of `file_picker_platform_interface` 5.0.0. [#1861](https://github.com/vicajilau/flutter_file_picker/issues/1861)
- **BREAKING CHANGE**: Requires `file_picker_platform_interface` 5.0.0, which no longer has `skipEntitlementsChecks()`. [#2246](https://github.com/vicajilau/flutter_file_picker/pull/2246)
- **BREAKING CHANGE**: Removed `pickFileAndDirectoryPaths()`, which only picked files here, as `pickFiles()` does. [#2224](https://github.com/vicajilau/flutter_file_picker/issues/2224)

## 2.3.0

- Added `saveFileFromStream()` on Windows. The data is only read after a location is chosen, and a replaced file is kept if the data fails. [#2368](https://github.com/vicajilau/flutter_file_picker/issues/2368)

## 2.2.0

- `saveFile()` limits the save dialog to `WindowsOptions.saveExtensions`. With `WindowsOptions.enforceSaveExtension` set to `false`, it keeps the name the user types instead of forcing a listed extension.
- Updated to `file_picker_platform_interface` 4.5.0. [#2373](https://github.com/vicajilau/flutter_file_picker/issues/2373)

## 2.1.0

- Picked files and folders are no longer added to the Windows recent documents list, so they stop showing in the app's taskbar Jump List. Set `WindowsOptions.addToRecent` to `true` to keep the previous behavior.
- `saveFile()` limits the save dialog to `allowedExtensions` again, and forces one of them, which 11.x did not. Requires `file_picker_platform_interface` 4.4.0. [#2369](https://github.com/vicajilau/flutter_file_picker/issues/2369)

## 2.0.2

- Fixed `pickFiles()`, `pickFile()` and `saveFile()` never completing when the dialog failed, such as with an `initialDirectory` that does not exist. They now throw the error. [#2314](https://github.com/vicajilau/flutter_file_picker/pull/2314)
- Fixed `lengthSync()` returning `null` for a file made from empty bytes, and `length()` reading it from disk instead. [#2313](https://github.com/vicajilau/flutter_file_picker/pull/2313)
- Fixed `FileType.media` offering images and videos as two separate filters, so only one kind showed at a time. They are now one filter, which also includes `webp`. [#2330](https://github.com/vicajilau/flutter_file_picker/pull/2330)

## 2.0.1

- Fixed `pickFileAndDirectoryPaths()` returning URI paths instead of Windows paths. [#2225](https://github.com/vicajilau/flutter_file_picker/issues/2225)

## 2.0.0

- **BREAKING CHANGE**: `PlatformFile.length()` now returns `Future<int?>` instead of `Future<int>`. Returns `null` when the length could not be determined (e.g. a failed disk read), instead of `0`, matching `lengthSync()`. [#2197](https://github.com/vicajilau/flutter_file_picker/issues/2197)

## 1.3.0

- Added `WindowsOptions.acceptLabel`, letting callers set the confirm ("OK") button text on `pickFile()`, `pickFiles()`, `getDirectoryPath()`, and `saveFile()` dialogs, via `IFileDialog.SetOkButtonLabel`. [#1861](https://github.com/vicajilau/flutter_file_picker/issues/1861)

## 1.2.0

- Implemented `PlatformFile.lengthSync()`. The picker only returns a file path, not its size, so this returns `null` on Windows, use `length()` to actually read it from disk.

## 1.1.0

- Migrated `pickFile()`, `pickFiles()`, and `saveFile()` from the legacy `GetOpenFileNameW`/`GetSaveFileNameW` common dialogs to the modern `IFileOpenDialog`/`IFileSaveDialog` COM APIs, the same pattern `getDirectoryPath()` already used. This is a prerequisite for supporting custom dialog button text and other Common Item Dialog features on those entry points. Fixes [#2173](https://github.com/vicajilau/flutter_file_picker/issues/2173).
- Removed the internal Win32 helpers tied to the legacy dialogs (`fileTypeToFileFilter`, `extractSelectedFilesFromOpenFileNameW`, `OPENFILENAMEW`, `GetOpenFileNameW`, `GetSaveFileNameW`, and the `ofn*` constants). These were implementation details of the removed dialog code, not part of the supported plugin API.
- Tightened the `file_picker_platform_interface` lower bound to `^3.2.0`. This package's `pickFile()`/`pickFiles()` signatures reference `DarwinOptions`, added in that version, so resolving against an older one would fail to compile.

## 1.0.2

- Fix saved files missing their extension when the user types a file name without one: set `lpstrDefExt` on `OPENFILENAMEW` so Windows appends the default extension (derived from the allowed extensions or the suggested file name). Fixes [#2139](https://github.com/vicajilau/flutter_file_picker/issues/2139).

## 1.0.1

- Improved package description, added example, and added missing API documentation.

## 1.0.0

- Initial release of Windows implementation package for `file_picker`.
