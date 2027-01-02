## 3.0.0

- **BREAKING CHANGE**: Removed the `allowedExtensions` parameter of `saveFile()`, deprecated in 13.x. Set `saveExtensions` in `darwinOptions`, `windowsOptions` or `linuxOptions` instead. [#2373](https://github.com/vicajilau/flutter_file_picker/issues/2373)
- **BREAKING CHANGE**: A pick throws a `PlatformException` with the `portal_error` code when the file chooser portal ends the request in some other way than a choice or a cancel. It used to return `null` or an empty list, the same as a cancel. [#2286](https://github.com/vicajilau/flutter_file_picker/issues/2286)
- **BREAKING CHANGE**: Migrated to `cross_file` 0.4.0. `PlatformFile.xFile` now returns the new `XFile` API. Requires Flutter 3.41 and Dart 3.11. [#2224](https://github.com/vicajilau/flutter_file_picker/issues/2224)
- **BREAKING CHANGE**: Removed the `bytes` parameter of `LinuxPlatformFile.fromPath()`. The plugin never passed it, and the file content is read on demand by `readAsBytes()` and `readAsByteStream()`. [#2224](https://github.com/vicajilau/flutter_file_picker/issues/2224)
- **BREAKING CHANGE**: `getDirectoryPath()` takes the new `darwinOptions` parameter of `file_picker_platform_interface` 5.0.0. [#1861](https://github.com/vicajilau/flutter_file_picker/issues/1861)
- **BREAKING CHANGE**: Requires `file_picker_platform_interface` 5.0.0, which no longer has `skipEntitlementsChecks()`. [#2246](https://github.com/vicajilau/flutter_file_picker/pull/2246)
- **BREAKING CHANGE**: Removed `pickFileAndDirectoryPaths()`, which only picked files here, as `pickFiles()` does. [#2224](https://github.com/vicajilau/flutter_file_picker/issues/2224)

## 2.2.0

- Added `saveFileFromStream()` on Linux. The data is only read after a location is chosen, and a replaced file is kept if the data fails. [#2368](https://github.com/vicajilau/flutter_file_picker/issues/2368)

## 2.1.0

- `saveFile()` filters the save dialog by `LinuxOptions.saveExtensions`.
- Updated to `file_picker_platform_interface` 4.5.0. [#2373](https://github.com/vicajilau/flutter_file_picker/issues/2373)

## 2.0.6

- `saveFile()` takes the new `allowedExtensions` parameter and ignores it. Requires `file_picker_platform_interface` 4.4.0. [#2369](https://github.com/vicajilau/flutter_file_picker/issues/2369)

## 2.0.5

- Fixed `FileType.media` not offering `.webp` images, which `FileType.image` already did. The media filter is now built from the image and video lists, so it can no longer drift from them. [#2360](https://github.com/vicajilau/flutter_file_picker/pull/2360)

## 2.0.4

- Fixed every portal request using the same `handle_token`, so two requests open at the same time could get mixed up. [#2315](https://github.com/vicajilau/flutter_file_picker/pull/2315)
- Fixed `lengthSync()` returning `null` for a file made from empty bytes, and `length()` reading it from disk instead. [#2313](https://github.com/vicajilau/flutter_file_picker/pull/2313)

## 2.0.3

- Widened the `dbus` dependency to `>=0.7.13 <0.9.0`.

## 2.0.2

- Fixed `pickFileAndDirectoryPaths()` returning percent-encoded paths that do not exist. [#2225](https://github.com/vicajilau/flutter_file_picker/issues/2225)

## 2.0.1

- Raised the `dbus` dependency lower bound to `^0.8.0`.

## 2.0.0

- **BREAKING CHANGE**: `PlatformFile.length()` now returns `Future<int?>` instead of `Future<int>`. Returns `null` when the length could not be determined (e.g. a failed disk read), instead of `0`, matching `lengthSync()`. [#2197](https://github.com/vicajilau/flutter_file_picker/issues/2197)

## 1.1.0

- Implemented `PlatformFile.lengthSync()`. XDG Desktop Portals only return a file path, not its size, so this returns `null` on Linux, use `length()` to actually read it from disk.

## 1.0.2

- Fixed `LinuxOptions.lockParentWindow` and `LinuxOptions.acceptLabel` being silently ignored. Passing a plain `LinuxOptions` fell back to a default `FilePickerLinuxOptions`, dropping whatever the caller had set, which is the exact API the deprecation on `FilePicker.pickFiles` points to. [#2183](https://github.com/vicajilau/flutter_file_picker/issues/2183)
- `FilePickerLinuxOptions` now accepts `acceptLabel`, so it no longer has to be traded away in order to set `parentWindow`.
- Documented the Linux specific options in the README, including that `lockParentWindow` needs `parentWindow` to have any visible effect.
- Expanded the package example to show resolving `parentWindow` at runtime, which is what makes `lockParentWindow` lock anything.
- Tightened the `file_picker_platform_interface` lower bound to `^3.2.0`. This package's `pickFile()`/`pickFiles()` signatures reference `DarwinOptions`, added in that version, so resolving against an older one would fail to compile.

## 1.0.1

- Relax `dbus` to `^0.7.13` so dependents can resolve `xml` 7. [#2130](https://github.com/vicajilau/flutter_file_picker/issues/2130)
- Improved package description, added example, and added missing API documentation.

## 1.0.0

- Initial release of Linux implementation package for `file_picker`.
- Added support for `acceptLabel` in `LinuxOptions` to customize the confirmation button label in file dialogs. [#2120](https://github.com/vicajilau/flutter_file_picker/pull/2120)
