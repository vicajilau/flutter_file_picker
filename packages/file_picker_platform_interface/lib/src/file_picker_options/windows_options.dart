import 'desktop_window_options.dart';

/// The options for the Windows file picker.
class WindowsOptions extends DesktopWindowOptions {
  /// Creates an instance of [WindowsOptions].
  const WindowsOptions({
    this.acceptLabel,
    this.addToRecent = false,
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
}
