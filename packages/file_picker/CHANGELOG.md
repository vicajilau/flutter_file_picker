## 13.5.0

- `saveFile()` passes `allowedExtensions` on again, so the save dialog of macOS and Windows accepts any of the listed extensions, as it did until 11.x. Typing `photo.png` after a suggested `photo.jpg` no longer gives `photo.png.jpg` on macOS. The other platforms ignore it. When the user types another extension, macOS forces one of the listed ones, as it did in 11.x, while Windows saves the typed name as is, so check the extension of the returned `Uri` if it matters. It is no longer deprecated, while `type` still is, since it never had an effect. Requires `file_picker_platform_interface` 4.5.0. [#2369](https://github.com/vicajilau/flutter_file_picker/issues/2369)
- `file_picker_darwin` 2.4.3 and 2.6.0 take `allowedExtensions`, 2.5.0 to 2.5.2 do not. A call that sets it needs one of the first two, so run `flutter pub upgrade file_picker_darwin` if an app is locked to 2.5.x. Calls without it work with any version.

