## 13.5.0

- `saveFile()` passes `allowedExtensions` on again, so the save dialog of macOS, Windows and Linux only saves with one of those extensions, as macOS did in 11.x. Android, iOS and web ignore it. Requires `file_picker_platform_interface` 4.4.0. [#2369](https://github.com/vicajilau/flutter_file_picker/issues/2369)
- `file_picker_darwin` 2.5.0 to 2.5.2 do not take `allowedExtensions`. Run `flutter pub upgrade file_picker_darwin` if a call that sets it fails.

