## 13.5.0

- `saveFile()` passes `allowedExtensions` on again, so the save dialog of macOS and Windows accepts any of the listed extensions, as it did until 11.x. Typing `photo.png` after a suggested `photo.jpg` no longer gives `photo.png.jpg` on macOS. The other platforms ignore it. When the user types another extension, both force one of the listed ones, so `Report.pdf` is saved as `Report.pdf.jpg`. On Windows this is new, since it only filtered the list in 11.x. It is no longer deprecated, while `type` still is, since it never had an effect. Requires `file_picker_platform_interface` 4.5.0. [#2369](https://github.com/vicajilau/flutter_file_picker/issues/2369)
- `file_picker_darwin` 2.4.3 and 2.6.0 take `allowedExtensions`, 2.5.0 to 2.5.2 do not. A call that sets it needs one of the first two, so run `flutter pub upgrade file_picker_darwin` if an app is locked to 2.5.x. Calls without it work with any version.

