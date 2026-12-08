import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

// What `PlatformFile.path` reports for the test file on the current platform,
// since `Uri.file` and `toFilePath` follow the platform's separators.
final testFilePath = Uri.file('/path/to/test_file.txt').toFilePath();

base class TestPlatformFile extends PlatformFile {
  TestPlatformFile({required this.name, required String path})
    : uri = Uri.file(path);

  @override
  final String name;

  @override
  final Uri uri;

  @override
  XFile get xFile => XFile.fileSystem(path: path ?? '');

  @override
  int? lengthSync() => 100;

  @override
  Future<int?> length() async => 100;

  @override
  Future<Uint8List> readAsBytes() async => Uint8List(0);

  @override
  Stream<Uint8List> readAsByteStream() => const Stream.empty();
}

typedef PickDirectoryCall = ({
  String? dialogTitle,
  String? initialDirectory,
  AndroidOptions options,
});

class MockFilePickerPlatform extends FilePickerPlatform
    with MockPlatformInterfaceMixin {
  DarwinOptions? lastDarwinOptions;

  List<String>? lastAllowedExtensions;

  PickDirectoryCall? lastPickDirectory;

  @override
  Future<Uri?> pickDirectory({
    String? dialogTitle,
    String? initialDirectory,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    lastDarwinOptions = darwinOptions;
    lastPickDirectory = (
      dialogTitle: dialogTitle,
      initialDirectory: initialDirectory,
      options: androidOptions,
    );
    return Uri.directory('/picked');
  }

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    void Function(FilePickerStatus status)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    lastDarwinOptions = darwinOptions;
    return TestPlatformFile(
      name: 'test_file.txt',
      path: '/path/to/test_file.txt',
    );
  }

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    void Function(FilePickerStatus status)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    lastDarwinOptions = darwinOptions;
    return [
      TestPlatformFile(name: 'test_file.txt', path: '/path/to/test_file.txt'),
    ];
  }

  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    String? initialDirectory,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    lastDarwinOptions = darwinOptions;
    return null;
  }

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    List<String>? allowedExtensions,
    void Function(FilePickerStatus status)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    lastDarwinOptions = darwinOptions;
    lastAllowedExtensions = allowedExtensions;
    return null;
  }
}

void main() {
  test(
    'FilePicker.pickFiles delegates to FilePickerPlatform.instance.pickFiles',
    () async {
      final mockPlatform = MockFilePickerPlatform();
      FilePickerPlatform.instance = mockPlatform;

      final files = await FilePicker.pickFiles();
      expect(files, isNotEmpty);
      expect(files.first.name, 'test_file.txt');
      expect(files.first.path, testFilePath);
    },
  );

  test('saveFile forwards allowedExtensions to the platform', () async {
    final mockPlatform = MockFilePickerPlatform();
    FilePickerPlatform.instance = mockPlatform;

    await FilePicker.saveFile(
      fileName: 'a.jpg',
      bytes: Uint8List.fromList([1]),
      allowedExtensions: ['jpg', 'png'],
    );

    expect(mockPlatform.lastAllowedExtensions, ['jpg', 'png']);
  });

  test('saveFile forwards the save extensions of the Darwin options', () async {
    final mockPlatform = MockFilePickerPlatform();
    FilePickerPlatform.instance = mockPlatform;

    await FilePicker.saveFile(
      fileName: 'a.jpg',
      bytes: Uint8List.fromList([1]),
      darwinOptions: const DarwinOptions(
        saveExtensions: ['jpg', 'png'],
        enforceSaveExtension: false,
      ),
    );

    expect(mockPlatform.lastDarwinOptions?.saveExtensions, ['jpg', 'png']);
    expect(mockPlatform.lastDarwinOptions?.enforceSaveExtension, isFalse);
  });

  test('pickDirectory delegates to the platform and returns its Uri', () async {
    final mockPlatform = MockFilePickerPlatform();
    FilePickerPlatform.instance = mockPlatform;
    const options = AndroidOptions();
    const darwinOptions = DarwinOptions(acceptLabel: 'Choose');

    final uri = await FilePicker.pickDirectory(
      dialogTitle: 'Pick a folder',
      initialDirectory: '/start',
      androidOptions: options,
      darwinOptions: darwinOptions,
    );

    expect(uri, Uri.directory('/picked'));
    expect(mockPlatform.lastPickDirectory?.dialogTitle, 'Pick a folder');
    expect(mockPlatform.lastPickDirectory?.initialDirectory, '/start');
    expect(mockPlatform.lastPickDirectory?.options, same(options));
    expect(mockPlatform.lastDarwinOptions, same(darwinOptions));
  });

  group('FilePicker Darwin options', () {
    late MockFilePickerPlatform mockPlatform;

    setUp(() {
      mockPlatform = MockFilePickerPlatform();
      FilePickerPlatform.instance = mockPlatform;
    });

    test('pickFiles forwards automatic by default', () async {
      final files = await FilePicker.pickFiles();

      expect(files, isNotEmpty);
      expect(files.first.name, 'test_file.txt');
      expect(files.first.path, testFilePath);
      expect(
        mockPlatform.lastDarwinOptions?.assetRepresentationMode,
        DarwinAssetRepresentationMode.automatic,
      );
    });

    test('pickFile and pickFiles forward every representation mode', () async {
      for (final mode in DarwinAssetRepresentationMode.values) {
        final options = DarwinOptions(assetRepresentationMode: mode);

        await FilePicker.pickFile(darwinOptions: options);
        expect(mockPlatform.lastDarwinOptions, same(options));

        await FilePicker.pickFiles(darwinOptions: options);
        expect(mockPlatform.lastDarwinOptions, same(options));
      }
    });

    test('getDirectoryPath forwards darwinOptions', () async {
      const options = DarwinOptions(acceptLabel: 'Choose');

      await FilePicker.getDirectoryPath(darwinOptions: options);
      expect(mockPlatform.lastDarwinOptions, same(options));
    });

    test('saveFile forwards darwinOptions', () async {
      const options = DarwinOptions(acceptLabel: 'Choose');

      await FilePicker.saveFile(
        fileName: 'a.txt',
        bytes: Uint8List.fromList([1]),
        darwinOptions: options,
      );
      expect(mockPlatform.lastDarwinOptions, same(options));
    });

    test('rejects non-automatic modes with compression', () {
      for (final mode in [
        DarwinAssetRepresentationMode.current,
        DarwinAssetRepresentationMode.compatible,
      ]) {
        expect(
          () => FilePicker.pickFiles(
            compressionQuality: 50,
            darwinOptions: DarwinOptions(assetRepresentationMode: mode),
          ),
          throwsArgumentError,
        );
      }
    });

    test('allows automatic mode with compression', () async {
      await FilePicker.pickFiles(
        compressionQuality: 50,
        darwinOptions: const DarwinOptions(),
      );

      expect(
        mockPlatform.lastDarwinOptions?.assetRepresentationMode,
        DarwinAssetRepresentationMode.automatic,
      );
    });
  });
}
