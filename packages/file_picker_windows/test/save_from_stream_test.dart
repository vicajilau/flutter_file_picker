import 'dart:io';
import 'dart:typed_data';

import 'package:windows_file_picker/windows_file_picker.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

class _Picker extends FilePickerWindows {
  _Picker(this.chosen);

  /// The path the dialog answers with, `null` for a canceled one.
  final String? chosen;

  @override
  Future<String?> showSaveDialog({
    required String fileName,
    String? dialogTitle,
    String? initialDirectory,
    List<String>? allowedExtensions,
    required WindowsOptions windowsOptions,
  }) async => chosen;
}

void main() {
  test('a canceled dialog never reads the data', () async {
    var read = false;
    Stream<Uint8List> data() async* {
      read = true;
    }

    final statuses = <FilePickerStatus>[];
    final uri = await _Picker(null).saveFileFromStream(
      fileName: 'a.txt',
      data: data(),
      mimeType: 'text/plain',
      onFileSaving: statuses.add,
    );

    expect(uri, isNull);
    expect(read, isFalse);
    expect(statuses, [FilePickerStatus.picking, FilePickerStatus.done]);
  });

  test('writes the data to the chosen file', () async {
    final directory = await Directory.systemTemp.createTemp('save_stream');
    addTearDown(() => directory.delete(recursive: true));
    final target = File.fromUri(directory.uri.resolve('a.txt'));

    final uri = await _Picker(target.path).saveFileFromStream(
      fileName: 'a.txt',
      data: Stream.value(Uint8List.fromList([1, 2, 3])),
      mimeType: 'text/plain',
    );

    expect(uri, Uri.file(target.path));
    expect(await target.readAsBytes(), [1, 2, 3]);
  });
}
