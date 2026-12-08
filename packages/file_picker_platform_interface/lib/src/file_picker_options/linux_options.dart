import 'desktop_window_options.dart';

/// The options for the Linux file picker.
class LinuxOptions extends DesktopWindowOptions {
  /// Creates an instance of [LinuxOptions].
  const LinuxOptions({
    this.acceptLabel,
    this.saveExtensions,
    super.lockParentWindow,
  });

  /// The label for the accept button of the file chooser dialog.
  ///
  /// See the `accept_label` option in the [XDG Desktop Portal FileChooser docs](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.impl.portal.FileChooser.html#org-freedesktop-impl-portal-filechooser-openfile).
  final String? acceptLabel;

  /// The file types the save dialog of `saveFile()` offers as a filter,
  /// without a leading dot (e.g. `['jpg', 'png']`). It replaces the deprecated
  /// `allowedExtensions` parameter of `saveFile()`, and takes precedence over
  /// it.
  ///
  /// The portal only filters the dialog, so it cannot force an extension onto
  /// the file name. Has no effect on the open dialogs.
  final List<String>? saveExtensions;
}
