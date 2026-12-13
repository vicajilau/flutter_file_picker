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

    expect(await target().readAsString(), 'abcd');
  });

  test('replaces all of a longer file', () async {
    await target().writeAsString('a much longer old content');

    await writeStreamToFile(target(), chunks(['new']));

    expect(await target().readAsString(), 'new');
  });

  test('leaves no new file behind when the data fails', () async {
    await expectLater(
      writeStreamToFile(target(), failing()),
      throwsA(isA<StateError>()),
    );

    expect(await target().exists(), isFalse);
  });

  test('keeps a replaced file when the data fails', () async {
    await target().writeAsString('original');

    await expectLater(
      writeStreamToFile(target(), failing()),
      throwsA(isA<StateError>()),
    );

    expect(await target().readAsString(), 'original');
  });

  test('does not touch a replaced file before all data arrived', () async {
    await target().writeAsString('original');
    final controller = StreamController<Uint8List>();

    final save = writeStreamToFile(target(), controller.stream);
    controller.add(Uint8List.fromList('new'.codeUnits));
    await pumpEventQueue();
    expect(await target().readAsString(), 'original');

    await controller.close();
    await save;
    expect(await target().readAsString(), 'new');
  });
}
