## 3.0.0

- **BREAKING CHANGE**: Removed the `allowedExtensions` parameter of `saveFile()`, deprecated in 13.x. Set `saveExtensions` in `darwinOptions`, `windowsOptions` or `linuxOptions` instead. [#2373](https://github.com/vicajilau/flutter_file_picker/issues/2373)
- **BREAKING CHANGE**: Requires `file_picker_platform_interface` 5.0.0. `getDirectoryPath()` now takes `darwinOptions`, and on macOS `DarwinOptions.acceptLabel` sets the confirm button text of its panel. [#1861](https://github.com/vicajilau/flutter_file_picker/issues/1861)
- **BREAKING CHANGE**: `getDirectoryPath()` and `pickFileAndDirectoryPaths()` throw every `PlatformException`, not just `window_not_found`. They used to return `null` or an empty list, the same as a cancel. A confirmed pick without a path, on iOS or macOS, now fails with `unknown_path` instead of returning `null` or an empty list. [#2286](https://github.com/vicajilau/flutter_file_picker/issues/2286)
- **BREAKING CHANGE**: Requires `file_picker_platform_interface` 5.0.0. `skipEntitlementsChecks()` is no longer an override, since the platform interface and `file_picker` 14.0.0 no longer have it. Call it on `FilePickerDarwin` directly. [#2246](https://github.com/vicajilau/flutter_file_picker/pull/2246)
- **BREAKING CHANGE**: Migrated to `cross_file` 0.4.0. `PlatformFile.xFile` now returns the new `XFile` API. Requires Flutter 3.41, Dart 3.11 and macOS 10.15. [#2224](https://github.com/vicajilau/flutter_file_picker/issues/2224)
- **BREAKING CHANGE**: Requires Flutter 3.41 and Dart 3.11, which provide `FlutterFramework` to plugins. `Package.swift` now depends on it, which Swift Package Manager builds warn about and future Flutter versions will require. [#2308](https://github.com/vicajilau/flutter_file_picker/issues/2308)
- **BREAKING CHANGE**: `compressionQuality` now recompresses the picked JPEG and HEIC images on iOS, keeping their format, name and metadata. It was sent to the native side but ignored since the Swift rewrite, so apps that pass it now get smaller images. Videos, PNG files and macOS are not affected. [#2224](https://github.com/vicajilau/flutter_file_picker/issues/2224)
- **BREAKING CHANGE**: `pickFileAndDirectoryPaths()` is no longer an override, since the platform interface and `file_picker` 14.0.0 no longer have it. Call it on `FilePickerDarwin` directly. Its `type` parameter, which had no effect, is removed. [#2224](https://github.com/vicajilau/flutter_file_picker/issues/2224)

## 2.8.0

- Added `saveFileFromStream()` on macOS. The data is only read after a location is chosen, and a replaced file is kept if the data fails. [#2368](https://github.com/vicajilau/flutter_file_picker/issues/2368)

## 2.7.1

- Fixed macOS pickers graying out packages, such as `.rtfd`, `.fcpbundle` or `.app` bundles, whose extension is in `allowedExtensions`. The panel now also accepts the package types declared for each extension. [#2389](https://github.com/vicajilau/flutter_file_picker/issues/2389)

## 2.7.0

- On macOS, `saveFile()` limits the save panel to `DarwinOptions.saveExtensions`, and `DarwinOptions.acceptLabel` sets its confirm button text. With `DarwinOptions.enforceSaveExtension` set to `false`, the panel keeps the name the user types instead of forcing a listed extension. iOS ignores them.
- Updated to `file_picker_platform_interface` 4.5.0. [#2373](https://github.com/vicajilau/flutter_file_picker/issues/2373)

## 2.6.0

- Fixed the iOS save sheet doing nothing on Save when `clearTemporaryFiles()` was called while it was open. The file being exported is now left in place until the save ends. [#2366](https://github.com/vicajilau/flutter_file_picker/issues/2366)
- `saveFile()` limits the macOS save panel to `allowedExtensions` again, and the panel forces one of them. iOS ignores it. Requires `file_picker_platform_interface` 4.4.0. [#2369](https://github.com/vicajilau/flutter_file_picker/issues/2369)

## 2.5.2

- Fixed `saveFile()` on iOS leaving its temporary export file behind after a save, a cancel or a failure. It is now deleted when the request ends, since the destination holds its own copy. [#2356](https://github.com/vicajilau/flutter_file_picker/issues/2356)

## 2.5.1

- Fixed `clearTemporaryFiles()` on iOS deleting everything in the app's temporary directory, including the files of the app and of other plugins. It now only removes the plugin's own `flutter_file_picker` folder. Copies made by earlier versions sit outside it, so they are left for iOS to clean up. [#2322](https://github.com/vicajilau/flutter_file_picker/pull/2322)
- Fixed two saves with the same file name on iOS sharing one temporary file. [#2322](https://github.com/vicajilau/flutter_file_picker/pull/2322)
- Fixed a pick losing its `onFileLoading` updates when another pick ended first, such as one from a second macOS window. It now also gets `done` when a pick is cancelled or fails. [#2321](https://github.com/vicajilau/flutter_file_picker/pull/2321)
- Fixed `lengthSync()` returning `null` for an empty file, and `length()` reading it again to find its size. A size that cannot be read is now left out instead of reported as 0. [#2313](https://github.com/vicajilau/flutter_file_picker/pull/2313)

## 2.5.0

- Added the `FlutterFramework` dependency to `Package.swift`, which Swift Package Manager builds warn about and future Flutter versions will require. It was lost when the Darwin code moved into this package. [#2308](https://github.com/vicajilau/flutter_file_picker/issues/2308)
- Requires Flutter 3.41 and Dart 3.11, the first versions that provide `FlutterFramework` to plugins.

## 2.4.3

- `saveFile()` limits the macOS save panel to `allowedExtensions` again, and the panel forces one of them. iOS ignores it. This is a backport for Flutter 3.38 to 3.40, since 2.5.0 and newer require Flutter 3.41. [#2369](https://github.com/vicajilau/flutter_file_picker/issues/2369)

## 2.4.2

- Fixed `onFileSaving` staying on `picking` when saving fails, and an error of the status stream escaping as an uncaught error.

## 2.4.1

- Fixed iOS pickers getting stuck in `multiple_request` when the picker is swiped away while still appearing. [#2291](https://github.com/vicajilau/flutter_file_picker/issues/2291)

## 2.4.0

- On macOS, `FilePickerDarwin(viewId:)` attaches the pickers to that Flutter view's window, and fails with `window_not_found` when that window is closed or hidden.

## 2.3.4

- On macOS, the pickers now open in the window the user is in, and still open when no window is visible instead of completing with `null`. [#2277](https://github.com/vicajilau/flutter_file_picker/pull/2277)

## 2.3.3

- The `load_failed` error on iOS now lists in its `details` why each picked item could not be loaded. [#2274](https://github.com/vicajilau/flutter_file_picker/pull/2274)

## 2.3.2

- Fixed picking a Live Photo on iOS copying its paired video too and leaving it in the temporary directory. Only the still image is loaded now. [#2260](https://github.com/vicajilau/flutter_file_picker/issues/2260)
- Fixed picking a package document on iOS, such as an `.rtfd`, returning an image from inside it. [#2259](https://github.com/vicajilau/flutter_file_picker/issues/2259)
- Fixed files picked with the iOS document picker being stored twice in the temporary directory. [#2261](https://github.com/vicajilau/flutter_file_picker/issues/2261)

## 2.3.1

- Fixed a pick on iOS where none of the picked items could be loaded completing with an empty list, as if the user had cancelled. It now throws a `PlatformException` with the `load_failed` code. [#2248](https://github.com/vicajilau/flutter_file_picker/issues/2248)

## 2.3.0

- Added `DarwinPlatformFile.assetIdentifier` for media picked from the iOS photo library, and support for `DarwinOptions(copyMedia: false)` to skip the copy. [#2245](https://github.com/vicajilau/flutter_file_picker/issues/2245)

## 2.2.0

- Added support for `DarwinOptions.orderedSelection`. Setting it to `false` restores swipe to select in the iOS photo library picker, which ordered selection disables. [#2241](https://github.com/vicajilau/flutter_file_picker/issues/2241)

## 2.1.4

- Fixed a partial swipe down on the iOS picker sheet completing the pick as cancelled while the picker stayed open, which dropped the files selected afterwards. [#2243](https://github.com/vicajilau/flutter_file_picker/issues/2243)

## 2.1.3

- Fixed `saveFile()` on macOS appending a second, lowercased extension to file names with a custom extension, such as `j.nme2mbAllpreset`. [#2238](https://github.com/vicajilau/flutter_file_picker/issues/2238)

## 2.1.2

- Fixed `initialDirectory` having no effect on macOS and iOS for `pickFile()`, `pickFiles()`, and `getDirectoryPath()`. [#2216](https://github.com/vicajilau/flutter_file_picker/issues/2216)

## 2.1.1

- Fixed picking multiple items on iOS silently returning nothing. `copyToTemporaryDirectory` derived its destination from the source's file name alone, which is not unique — photos edited in the Photos app are exported under a fixed name, and Live Photos arrive as `.pvt` packages. Those copies run concurrently, so colliding names raced: one item would remove the file another was still copying, both `copyItem` calls then threw and both items were dropped by the `compactMap` over the resolved results. When every item lost the race the picker called back with `nil`, reaching Dart as an empty list — indistinguishable from the user cancelling. Each item is now copied into its own freshly created subdirectory.

## 2.1.0

- Added support for UIScene on iOS.

## 2.0.0

- **BREAKING CHANGE**: `PlatformFile.length()` now returns `Future<int?>` instead of `Future<int>`. Returns `null` when the length could not be determined (e.g. a failed disk read), instead of `0`, matching `lengthSync()`. [#2197](https://github.com/vicajilau/flutter_file_picker/issues/2197)
- Removed the native code path behind `withData` on iOS, dead since the Dart facade stopped forwarding it (`file_picker` 12.0.0). Picked files are no longer eagerly read into memory on the platform side; `PlatformFile.readAsBytes()` already reads lazily on demand. [#2202](https://github.com/vicajilau/flutter_file_picker/issues/2202)

## 1.2.0

- Added `DarwinOptions.acceptLabel`, letting callers set the confirm button text (`NSOpenPanel.prompt`) on macOS for `pickFile()`/`pickFiles()`. Has no effect on iOS, `UIDocumentPickerViewController` has no equivalent there. [#1861](https://github.com/vicajilau/flutter_file_picker/issues/1861)

## 1.1.0

- Implemented `PlatformFile.lengthSync()`, returning the length iOS/macOS already reports for a picked file synchronously, without doing any I/O.

## 1.0.4

- `skipEntitlementsChecks()` now overrides the new `FilePickerPlatform.skipEntitlementsChecks()` hook instead of being called through a type test on `FilePickerPlatform.instance`. No behavior change on iOS or macOS.
- Added `DarwinOptions.assetRepresentationMode` support on iOS, mapped to `PHPickerConfiguration.preferredAssetRepresentationMode`. Requesting `current` or `compatible` lets large HEVC, HDR, or slow-motion videos skip the transcoding `automatic` (the default) would otherwise require. Non-automatic modes require `compressionQuality` to be `0`.

## 1.0.3

- Fixed a regression where `PrivacyInfo.xcprivacy` was never being bundled by Swift Package Manager, because SwiftPM resolves resource paths relative to the target's own directory. [#2175](https://github.com/vicajilau/flutter_file_picker/issues/2175)

## 1.0.2

- Fixed a crash (`FileSystemException`/`OSError: Is a directory`) when picking a Live Photo from the iOS gallery. Live Photos are saved by iOS as `.pvt` packages (directories), which `loadFileRepresentation(forTypeIdentifier: UTType.item...)` returned as-is; the still image contained in the package is now extracted instead.
- Fixed `getDirectoryPath`, `pickFiles`, `pickFileAndDirectoryPaths`, and `saveFile` on macOS defaulting to the sandbox container's `Data` folder instead of the user's real home directory when no `initialDirectory` is provided and the app has App Sandbox enabled.
- Fixed the Save dialog on macOS auto-selecting the file extension along with the rest of the file name, making it easy to accidentally delete the extension when renaming. The extension is now hidden by default via `NSSavePanel.isExtensionHidden`.
- Fixed bundle-like directories (e.g. `.app`, `.fcpbundle`) not being selectable as files on macOS file pickers, a regression since 8.2.0. `NSOpenPanel.treatsFilePackagesAsDirectories` is now explicitly set to `false` so these are presented as selectable files, matching Finder and other native apps.
- Fixed `saveFile` on macOS never enforcing an extension on the destination file when the user cleared it from the suggested name. `allowedExtensions` is not forwarded to `saveFile` yet, so the dialog now falls back to the extension of the suggested file name.
- Fixed `saveFile` returning a scheme-less, percent-encoded `Uri` on macOS instead of a proper `file://` Uri, unlike Windows and Linux.
- Added `FilePickerDarwin.skipEntitlementsChecks()`, letting non-sandboxed macOS apps opt out of the App Sandbox entitlement checks performed before showing a dialog. This was previously only reachable through a deprecated, no-op method on `FilePicker` in the root package.
- Fixed a brief UI freeze on macOS right when calling `pickFiles`, `pickFileAndDirectoryPaths`, `getDirectoryPath`, or `saveFile`. The entitlement check now runs on a background queue before the dialog is created, instead of blocking the main thread synchronously.

## 1.0.1

- Fixed `pickFileAndDirectoryPaths` never returning directories on iOS and macOS. It now calls the native combined file and directory picker instead of silently falling back to file only selection.
- Fixed `MissingPluginException` on macOS by registering the event channel stream handler.
- Fixed method channel handling on macOS to support all file types and actions (`any`, `image`, `video`, `audio`, `media`, `custom`, `dir`, `save`).
- Fixed `saveFile` on macOS not writing the provided file `bytes` to the chosen location.
- Added safe argument unwrapping in macOS handler to prevent runtime crashes when arguments are null.
- Added native `UTType` file type filtering for macOS file dialogs.
- Improved package description, added example, and added missing API documentation.

## 1.0.0

- Initial release of iOS and macOS implementation package for `file_picker`.
