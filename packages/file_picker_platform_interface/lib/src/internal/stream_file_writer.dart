import 'dart:io';
import 'dart:typed_data';

/// Writes the chunks of [data] to [target], the file picked in a save dialog.
///
/// A file that does not exist yet is written directly and removed if the save
/// fails. An existing one is only opened once all of [data] has arrived in a
/// temporary file, so a failure before that leaves it as it was. That file goes
/// in the system temporary directory, since a sandboxed app may only reach the
/// picked file and not its directory.
Future<void> writeStreamToFile(File target, Stream<Uint8List> data) async {
  if (!target.existsSync()) {
    try {
      await _write(target, data);
    } catch (_) {
      try {
        await target.delete();
      } on FileSystemException {
        // It was never created. The failure of the save is what matters.
      }
      rethrow;
    }
    return;
  }

  final directory = await Directory.systemTemp.createTemp('file_picker_save');
  try {
    final temporary = File.fromUri(directory.uri.resolve('data'));
    await _write(temporary, data);
    await _write(target, temporary.openRead().cast<Uint8List>());
  } finally {
    await directory.delete(recursive: true);
  }
}

Future<void> _write(File file, Stream<Uint8List> data) async {
  final output = await file.open(mode: FileMode.write);
  try {
    await for (final chunk in data) {
      await output.writeFrom(chunk);
    }
  } finally {
    await output.close();
  }
}
