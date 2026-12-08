import 'desktop_window_options.dart';

/// The options for the Windows file picker.
class WindowsOptions extends DesktopWindowOptions {
  /// Creates an instance of [WindowsOptions].
  const WindowsOptions({
    this.acceptLabel,
    this.addToRecent = false,
    this.saveExtensions,
    this.enforceSaveExtension = true,
    super.lockParentWindow,
  });

  /// The label for the confirm ("OK") button of the file dialog.
  ///
  /// Maps to `IFileDialog::SetOkButtonLabel`.
  final String? acceptLabel;

  /// Whether the picked files and folders are added to the Windows recent
  /// documents list.
  ///
  /// Windows files those entries under the process's AppUserModelID, so they
  /// show up in the app's taskbar Jump List, even if the app only imported or
  /// exported them. They also show up in Explorer's Recent and Quick Access.
  /// It is `false` by default; set it to `true` to keep them.
  ///
  /// Maps to the absence of `FOS_DONTADDTORECENT` in `IFileDialog::SetOptions`.
  final bool addToRecent;

  /// The file types the save dialog of `saveFile()` offers, without a leading
  /// dot (e.g. `['jpg', 'png']`). It replaces the deprecated
  /// `allowedExtensions` parameter of `saveFile()`, and takes precedence over
  /// it.
  ///
  /// It filters the dialog, and by default it also forces one of the listed
  /// extensions onto the file name, see [enforceSaveExtension]. Has no effect
  /// on the open dialogs.
  final List<String>? saveExtensions;

  /// Whether the save dialog forces one of the [saveExtensions] onto the file
  /// name.
  ///
  /// It is `true` by default: the user can pick any of them by typing the
  /// extension, the first one is added when none is typed, and typing another
  /// one adds a listed one, so `Report.pdf` is saved as `Report.pdf.jpg`. The
  /// plugin does not convert the bytes, so check the extension of the returned
  /// `Uri` if the app writes a different format for each one. With `false`,
  /// the dialog only offers the list and keeps the name the user typed.
  ///
  /// Maps to `FOS_STRICTFILETYPES` in `IFileDialog::SetOptions`. Has no effect
  /// without [saveExtensions].
  final bool enforceSaveExtension;
}
