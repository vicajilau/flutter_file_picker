## 5.0.0

- **BREAKING CHANGE**: Migrated to `cross_file` 0.4.0. `PlatformFile.xFile` now returns the new `XFile` API. Requires Flutter 3.41 and Dart 3.11. Picked files are read through `cross_file_web`. [#2224](https://github.com/vicajilau/flutter_file_picker/issues/2224)
- **BREAKING CHANGE**: Removed the `allowedExtensions` parameter of `saveFile()`, deprecated in 13.x. Implementations must drop it from `saveFile()`; the extensions come from the platform options. [#2373](https://github.com/vicajilau/flutter_file_picker/issues/2373)
- **BREAKING CHANGE**: Removed `withData`, `withReadStream` and `readSequential` from `FilePickerWebOptions`, deprecated since 4.1.0. Picked files are no longer read at pick time, use `readAsBytes()` or `readAsByteStream()`. [#2224](https://github.com/vicajilau/flutter_file_picker/issues/2224)
- **BREAKING CHANGE**: Removed the `bytes` and `readStream` parameters of `WebPlatformFile`.
- **BREAKING CHANGE**: `getDirectoryPath()` takes the new `darwinOptions` parameter of `file_picker_platform_interface` 5.0.0. [#1861](https://github.com/vicajilau/flutter_file_picker/issues/1861)
- **BREAKING CHANGE**: Requires `file_picker_platform_interface` 5.0.0, which no longer has `skipEntitlementsChecks()`. [#2246](https://github.com/vicajilau/flutter_file_picker/pull/2246)

## 4.4.0

- Fixed a picked file being lost, with an empty result, when the browser delivered it more than 500 ms after the window had the focus again. A cancellation is now only taken from the `cancel` event of the file input, so it no longer depends on timing and is reported at once. [#2359](https://github.com/vicajilau/flutter_file_picker/issues/2359)
- Deprecated `FilePickerWebOptions.cancelUploadOnWindowBlur`, which now has no effect.
- On a browser without the `cancel` event, such as Safari before 16.4 or Chrome and Edge before 113, a canceled pick stays pending until another one is started, which completes it with an empty result.

## 4.3.0

- Updated to `file_picker_platform_interface` 4.5.0. [#2373](https://github.com/vicajilau/flutter_file_picker/issues/2373)

## 4.2.3

- `saveFile()` takes the new `allowedExtensions` parameter and ignores it. Requires `file_picker_platform_interface` 4.4.0. [#2369](https://github.com/vicajilau/flutter_file_picker/issues/2369)

## 4.2.2

- Documented in the README that `saveFile()` holds the whole file in memory, that Safari cannot save a file of 2 GiB or more, and how to run the WebAssembly build on Safari and Firefox. [#2354](https://github.com/vicajilau/flutter_file_picker/pull/2354)

## 4.2.1

- Fixed a pick started while another one was open leaving the first one waiting forever. The first one now completes with an empty list. [#2324](https://github.com/vicajilau/flutter_file_picker/pull/2324)
- `onFileLoading` now also gets `done` when the user cancels the picker. [#2324](https://github.com/vicajilau/flutter_file_picker/pull/2324)
- Fixed `FileType.media` not filtering anything, since its `accept` filter separated the types with `|` instead of a comma. [#2323](https://github.com/vicajilau/flutter_file_picker/pull/2323)
- Fixed `lengthSync()` and `length()` treating an empty file as one of unknown size. [#2313](https://github.com/vicajilau/flutter_file_picker/pull/2313)
- Fixed `saveFile()` rejecting an empty file. [#2331](https://github.com/vicajilau/flutter_file_picker/pull/2331)

## 4.2.0

- Added `FilePickerWebOptions.saveMode`. `WebSaveFileMode.dialog` saves through the browser's save dialog, and `supportsShowSaveFileDialog` tells whether the browser supports it. [#1732](https://github.com/vicajilau/flutter_file_picker/issues/1732)

## 4.1.0

- `readAsByteStream()` now always emits evenly sized chunks of `WebPlatformFile.streamChunkSize` (1 MiB), except the last one, with or without `withReadStream`. With `withReadStream` the chunks used to be 1,000,000 bytes. [#2223](https://github.com/vicajilau/flutter_file_picker/issues/2223)
- Deprecated `withData`, `withReadStream` and `readSequential` in `FilePickerWebOptions`. Picked files are read on demand by `readAsBytes()` and `readAsByteStream()`. They will be removed in the next major version.

## 4.0.1

- Fixed picking files on Safari (macOS and iOS) never returning the selection. [#2222](https://github.com/vicajilau/flutter_file_picker/issues/2222)
- Fixed a selection being reported as cancelled when the window regained focus before the `change` event.
- Fixed `readAsBytes()` and `readAsByteStream()` hiding read failures. A failed stream now emits an error instead of ending early with a truncated file. [#2229](https://github.com/vicajilau/flutter_file_picker/issues/2229)
- Fixed picking files larger than 2 GB on web with the default options. [#2223](https://github.com/vicajilau/flutter_file_picker/issues/2223)
- An empty picked file now also gets a valid `blob:` URL instead of an empty one.
- Fixed `pickFiles()`/`pickFile()` never completing when processing the picked files failed.

## 4.0.0

- **BREAKING CHANGE**: `PlatformFile.length()` now returns `Future<int?>` instead of `Future<int>`. Returns `null` when the length could not be determined (e.g. a failed disk read), instead of `0`, matching `lengthSync()`. [#2197](https://github.com/vicajilau/flutter_file_picker/issues/2197)
- Fixed `FilePickerWebOptions.readSequential` having no effect. Files are now genuinely read one at a time when `true`, and concurrently (the default) when `false`, preserving selection order in the result either way. [#2206](https://github.com/vicajilau/flutter_file_picker/issues/2206)

## 3.1.0

- Implemented `PlatformFile.lengthSync()`, returning the browser's `File.size` (or the loaded bytes' length) synchronously, without doing any I/O.

## 3.0.3

- Tightened the `file_picker_platform_interface` lower bound to `^3.2.0`. This package's `pickFile()`/`pickFiles()` signatures reference `DarwinOptions`, added in that version, so resolving against an older one would fail to compile.

## 3.0.2

- Fixed the `window` `focus` listener used to detect a cancelled picker dialog never being removed after use. `removeEventListener` was passed a freshly created `.toJS` function object on every call, which never matches the one originally passed to `addEventListener`, so the listener leaked on `window` on every `pickFiles`/`pickFile` call. The JS function references are now cached and reused for both add and remove.

## 3.0.1

- Improved package description, added example, and added missing API documentation.

## 3.0.0

* Unified Web platform release for federated `file_picker` architecture using `package:web` and `dart:js_interop`.

## 2.0.0

* Deprecates plugin in favor of standalone `file_picker` for all platforms.

## 1.0.2+1

* Fix custom filter String creation.

## 1.0.2

* Addresses an issue that would cause dot being required on filters for web (#343).

## 1.0.1+2

* Bumps `file_picker_platform_interface` dependency version.

## 1.0.1+1

* Updates homepage & description.

## 1.0.1

* Updates API to support `onFileLoading` from `FilePickerInterface`.

## 1.0.0

* Adds public API documentation and updates `file_picker_platform_interface` dependency.

## 0.0.2

* Added no-op iOS podspec to prevent build issues on iOS.

## 0.0.1

* Creation of File Picker Web project draft.
