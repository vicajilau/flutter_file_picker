import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:windows_file_picker/src/stream_file_writer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('stream_file_writer');
  });

  tearDown(() => directory.delete(recursive: true));

  File target() => File.fromUri(directory.uri.resolve('target.txt'));

  Stream<Uint8List> chunks(List<String> values) =>
      Stream.fromIterable(values.map((v) => Uint8List.fromList(v.codeUnits)));

  Stream<Uint8List> failing() async* {
    yield Uint8List.fromList('half'.codeUnits);
    throw StateError('render failed');
  }

  test('writes a new file', () async {
    await writeStreamToFile(target(), chunks(['ab', 'cd']));

    expect(target().readAsStringSync(), 'abcd');
  });

  test('replaces all of a longer file', () async {
    target().writeAsStringSync('a much longer old content');

    await writeStreamToFile(target(), chunks(['new']));

    expect(target().readAsStringSync(), 'new');
  });

  test('leaves no new file behind when the data fails', () async {
    await expectLater(
      writeStreamToFile(target(), failing()),
      throwsA(isA<StateError>()),
    );

    expect(target().existsSync(), isFalse);
  });

  test('keeps a replaced file when the data fails', () async {
    target().writeAsStringSync('original');

    await expectLater(
      writeStreamToFile(target(), failing()),
      throwsA(isA<StateError>()),
    );

    expect(target().readAsStringSync(), 'original');
  });

  test('does not touch a replaced file before all data arrived', () async {
    target().writeAsStringSync('original');
    final controller = StreamController<Uint8List>();

    final save = writeStreamToFile(target(), controller.stream);
    controller.add(Uint8List.fromList('new'.codeUnits));
    await pumpEventQueue();
    expect(target().readAsStringSync(), 'original');

    await controller.close();
    await save;
    expect(target().readAsStringSync(), 'new');
  });
}
