## 3.0.0

- **BREAKING CHANGE**: Removed the `allowedExtensions` parameter of `saveFile()`, deprecated in 13.x. Implementations must drop it from `saveFile()`; the extensions come from the platform options. [#2373](https://github.com/vicajilau/flutter_file_picker/issues/2373)
- **BREAKING CHANGE**: `FileType.custom` throws a `PlatformException` with code `unsupported_extension` before opening the picker if any requested extension has no MIME type in Android's mapping. This includes lists where none are known, which used to allow every file. Use `FileType.any` without `allowedExtensions` and validate the returned files in your app. [#2307](https://github.com/vicajilau/flutter_file_picker/issues/2307)
- **BREAKING CHANGE**: `saveFile()` returns the `content://` URI of the saved document. It used to return a `Uri` with only the path of that URI, such as `/document/primary:Download/report.pdf`, which could not open the file again.
- **BREAKING CHANGE**: `getDirectoryPath()` takes the new `darwinOptions` parameter of `file_picker_platform_interface` 5.0.0. [#1861](https://github.com/vicajilau/flutter_file_picker/issues/1861)
- **BREAKING CHANGE**: `getDirectoryPath()` throws a `PlatformException` when the pick fails, such as an `unknown_path` for a folder that cannot be resolved, or an `already_active` for a second pick while one is open. It used to return `null`, the same as a cancel. [#2286](https://github.com/vicajilau/flutter_file_picker/issues/2286)
- **BREAKING CHANGE**: Requires `file_picker_platform_interface` 5.0.0, which no longer has `skipEntitlementsChecks()`. [#2246](https://github.com/vicajilau/flutter_file_picker/pull/2246)
- Added `FilePickerAndroidOptions.mimeTypes`. With `FileType.custom`, the picker filters by these MIME types instead of looking up `allowedExtensions`, so files with an extension Android has no MIME type for can be picked with a filter. [#2333](https://github.com/vicajilau/flutter_file_picker/issues/2333)
- `pickDirectory()`, added in 2.2.0, also takes `darwinOptions`, which it ignores. [#2224](https://github.com/vicajilau/flutter_file_picker/issues/2224)
- **BREAKING CHANGE**: Removed `pickFileAndDirectoryPaths()`, which only picked files here, as `pickFiles()` does. [#2224](https://github.com/vicajilau/flutter_file_picker/issues/2224)
- **BREAKING CHANGE**: `pickFiles()` and `pickFile()` fail with `load_failed`, the code iOS uses, when any picked file cannot be copied into the app cache, such as a cloud document the provider cannot fetch. `pickFiles()` used to leave that file out and succeed with the others, and a pick where no file could be copied failed with `unknown_path`. The error's message names each file that could not be read and why, and its `details` list them as maps with the file's `index` among the picked ones, its `name` and `uri`, the exception's simple class name as `error`, and its `message`. A pick restored by `retrieveLostData()` carries the same details. [#2383](https://github.com/vicajilau/flutter_file_picker/pull/2383)
- An image that cannot be compressed, or a document whose name would place its copy outside the cache, now counts as a file that cannot be read, instead of failing the pick with `file_picker_error`. With `copyToCache: false` a document is not opened, so one that cannot be read is still returned. [#2383](https://github.com/vicajilau/flutter_file_picker/pull/2383)
- A pick that fails because a file cannot be read deletes the copy it made of each file it did read, and takes no persistable grant for any picked file. The intermediate file of a compressed image is left in the cache, as after a successful pick. [#2383](https://github.com/vicajilau/flutter_file_picker/pull/2383)

## 2.4.2

- Fixed `onFileLoading` and `onFileSaving` reporting `FilePickerStatus.done` twice for every pick and save since 2.1.5. [#2397](https://github.com/vicajilau/flutter_file_picker/issues/2397)

## 2.4.1

- Fixed saving over an existing file leaving the end of its old content behind when the new content is shorter. [#2387](https://github.com/vicajilau/flutter_file_picker/issues/2387)
- Fixed a failed `saveFileFromStream()` deleting the file the user chose to replace. Replacing a file now needs extra free space for a temporary copy. [#2387](https://github.com/vicajilau/flutter_file_picker/issues/2387)

## 2.4.0

- Updated to `file_picker_platform_interface` 4.5.0. [#2373](https://github.com/vicajilau/flutter_file_picker/issues/2373)

## 2.3.0

- Added `saveFileFromStream()`, which writes a `Stream<Uint8List>` into the document the user picked, one chunk at a time. [#2358](https://github.com/vicajilau/flutter_file_picker/issues/2358)
- `saveFile()` takes the new `allowedExtensions` parameter and ignores it. Requires `file_picker_platform_interface` 4.4.0. [#2369](https://github.com/vicajilau/flutter_file_picker/issues/2369)

## 2.2.2

- Fixed a detached activity being kept in memory, because the plugin left its `EventChannel` handler and its references to the activity in place. [#2365](https://github.com/vicajilau/flutter_file_picker/pull/2365)
- Fixed `clearTemporaryFiles()` leaving behind a temporary file for each compressed image. [#2365](https://github.com/vicajilau/flutter_file_picker/pull/2365)

## 2.2.1

- `getDirectoryPath()` now logs every failure it turns into `null`, with its code and message, instead of only `unknown_path`, so a refused directory pick leaves a trace. It still returns `null`, use `pickDirectory()` to get the error. [#2286](https://github.com/vicajilau/flutter_file_picker/issues/2286)

## 2.2.0

- Added `pickDirectory()`, which returns the `content://` tree URI of the picked directory. Without `FilePickerAndroidOptions`, the grant is transient and read only. Unlike `getDirectoryPath()`, a failure is thrown and `null` only means the user canceled. Requires `file_picker_platform_interface` 4.3.0.
- Added `AndroidSAFOptions.copyToCache`, `true` by default. With `copyToCache: false` a picked document is not copied into the app cache: the file reports its `content://` URI and the size the document provider reports, or no size when it reports none. Meant for large files such as videos, where a second copy costs storage and time. The plugin does not read content URIs itself, so `readAsBytes()`, `readAsByteStream()` and `xFile` do not work for these files, and the app has to read the URI through the system. [#1839](https://github.com/vicajilau/flutter_file_picker/issues/1839)

## 2.1.6

- Fixed the Android build failing with `Extension of type 'LibraryExtension' does not exist` when the app sets `android.newDsl=true` with Android Gradle Plugin 9. The plugin now configures the public `com.android.build.api.dsl.LibraryExtension`, which works with both the old and the new DSL. [#2336](https://github.com/vicajilau/flutter_file_picker/issues/2336)

## 2.1.5

- Fixed two documents with the same name, picked in the same millisecond, sharing one cached copy, and a copy that failed halfway staying in the cache. [#2318](https://github.com/vicajilau/flutter_file_picker/pull/2318)
- Fixed `onFileLoading` losing its status updates when a second pick started while one was still open. It now also gets `done` when a pick is cancelled or fails. [#2317](https://github.com/vicajilau/flutter_file_picker/pull/2317)
- Fixed `saveFile()` reporting success when the document provider gave nothing to write to, leaving the file empty. [#2320](https://github.com/vicajilau/flutter_file_picker/pull/2320)
- Fixed `lengthSync()` returning `null` for an empty file, and `length()` reading it again to find its size. [#2313](https://github.com/vicajilau/flutter_file_picker/pull/2313)
- The bytes of a saved file are released when the save ends, instead of staying in memory until the next one. [#2319](https://github.com/vicajilau/flutter_file_picker/pull/2319)
- Fixed a compressed image being reported as picked when the encoder failed, leaving a broken or partial file. The partial file is now removed, and the decoded image is released from memory as soon as it is written. [#2328](https://github.com/vicajilau/flutter_file_picker/pull/2328)
- Fixed compressing an image whose provider reports no type crashing instead of falling back to JPEG. [#2329](https://github.com/vicajilau/flutter_file_picker/pull/2329)

## 2.1.4

- Fixed `allowedExtensions` in upper case, such as `CSV`, missing the `text/csv` filter that Google Drive needs.
- Fixed `saveFile()` not recognizing an upper case extension with an `I`, such as `backup.ZIP`, on devices set to Turkish.

## 2.1.3

- Fixed picks and saves that never completed, leaving every later pick failing with `already_active`, when the picker or the save dialog ended with an unexpected result code, when a save came back without a location, or when a pick had no type. They now fail with `unknown_result` or `invalid_type`.
- Fixed the results of activities started by other plugins failing a pending pick.
- Fixed a `SecurityException` while writing a saved file crashing the app instead of failing the save.
- Fixed `onFileSaving` staying on `picking` when saving fails, and an error of the status stream escaping as an uncaught error.

## 2.1.2

- Fixed `explorer_not_found` on Android 11+ devices that hide the documents picker from apps, such as some Xiaomi HyperOS versions. [#2282](https://github.com/vicajilau/flutter_file_picker/pull/2282)
- The picker now opens directly and only reports `explorer_not_found` when no app can handle it, instead of asking Android first, which can miss apps hidden from the plugin.

## 2.1.1

- Fixed `AndroidSAFOptions` being ignored, so the grant, access mode and persistence they request now apply. [#2257](https://github.com/vicajilau/flutter_file_picker/issues/2257)
- Picking several files now fails with `unknown_path` when none of them can be read, instead of returning an empty list as if the user cancelled. [#2262](https://github.com/vicajilau/flutter_file_picker/issues/2262)

## 2.1.0

- Added `FilePickerAndroid.retrieveLostData()`, to recover the files picked when Android destroys the activity while the picker is open. [#1258](https://github.com/vicajilau/flutter_file_picker/issues/1258)

## 2.0.1

- Fixed `pickFileAndDirectoryPaths()` returning percent-encoded paths that do not exist. [#2225](https://github.com/vicajilau/flutter_file_picker/issues/2225)

## 2.0.0

- **BREAKING CHANGE**: `PlatformFile.length()` now returns `Future<int?>` instead of `Future<int>`. Returns `null` when the length could not be determined (e.g. a failed disk read), instead of `0`, matching `lengthSync()`. [#2197](https://github.com/vicajilau/flutter_file_picker/issues/2197)
- Removed the native code paths behind `withData`, dead since the Dart facade stopped forwarding it (`file_picker` 12.0.0). Picked files are no longer eagerly read into memory on the platform side; `PlatformFile.readAsBytes()` already reads lazily on demand. [#2202](https://github.com/vicajilau/flutter_file_picker/issues/2202)

## 1.1.1

- Fixed `saveFile()` garbling the file name for extensions Android doesn't recognize, e.g. saving `trace.gpx` produced `trace.gpx.xml.gpx`. [#2199](https://github.com/vicajilau/flutter_file_picker/issues/2199)

## 1.1.0

- Implemented `PlatformFile.lengthSync()`, returning the length Android already reports for a picked file synchronously.

## 1.0.4

- Restored the module local `buildscript` classpath (AGP 8.5.2, Kotlin Gradle Plugin 1.8.22) that #2154 removed. It fixed `Unresolved reference compileSdk/namespace/minSdk` on project configurations using AGP 9 with `android.newDsl=false` and custom root level Gradle configuration, reported and confirmed fixed against a real affected project in [#2170](https://github.com/vicajilau/flutter_file_picker/issues/2170).

  This is a temporary workaround, not a permanent fix. Pinning an older AGP via a module's own `buildscript` classpath while the consuming app applies a newer one through the `plugins` block is generally discouraged, and #2154 removed it for exactly that reason. Restoring it papers over a gap in Flutter's own AGP 9 `newDsl` migration, which is still in progress ([flutter/flutter#180137](https://github.com/flutter/flutter/issues/180137)): the interim compatibility shim that lets `android.newDsl=false` projects use AGP 9 does not appear to reliably reach plugin modules that don't declare their own classpath, at least for some custom root level Gradle setups. Remove this block again once that migration lands upstream and `android.newDsl=false` is no longer needed.

## 1.0.3

- Tightened the `file_picker_platform_interface` lower bound to `^3.2.0`. This package's `pickFile()`/`pickFiles()` signatures reference `DarwinOptions`, added in that version, so resolving against an older one would fail to compile.

## 1.0.2

- Removed the stale `buildscript` classpath from the Android module, which pinned AGP 8.5.2 and Kotlin Gradle Plugin 1.8.22 in a module that supports AGP 9 and Kotlin 2.3. [#2154](https://github.com/vicajilau/flutter_file_picker/pull/2154)
- Fixed `allowedExtensions` filters being discarded entirely and falling back to showing all files when only some of the requested extensions had no mime type known to Android (e.g. `pfx`, `p12`). Now the extensions that do resolve to a mime type are still used to filter, and `*/*` is only used when none of them resolve.

## 1.0.1

- Improved package description, added example, and added missing API documentation.

## 1.0.0

- Initial release of Android implementation package for `file_picker`.
- Removed the Apache Tika dependency (~300 KB) used for MIME type detection in `saveFile()`. MIME types are now resolved from the file name extension via `MimeTypeMap`, with `URLConnection.guessContentTypeFromStream` as a content-sniffing fallback when no extension is available. [#2101](https://github.com/vicajilau/flutter_file_picker/issues/2101)
