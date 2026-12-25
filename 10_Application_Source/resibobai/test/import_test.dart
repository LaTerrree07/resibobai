import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/app/import_controller.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/utils/archive_paths.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/import_models.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/repositories/picker_port.dart';
import 'package:resibobai/data/services/archive_storage_service.dart';
import 'package:resibobai/data/services/image_validator.dart';
import 'package:resibobai/data/services/import_service.dart';
import 'package:resibobai/data/services/startup_reconciler.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

// 1x1 PNG.
final Uint8List _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);

class _ScriptedPicker implements ImagePickerPort {
  _ScriptedPicker({this.picked = const <PickedImage>[], this.lost = const <PickedImage>[]});
  final List<PickedImage> picked;
  final List<PickedImage> lost;

  @override
  Future<List<PickedImage>> pickImages() async => picked;

  @override
  Future<List<PickedImage>> retrieveLostImages() async => lost;
}

class _FailingStorage extends ArchiveStorageService {
  _FailingStorage({required super.rootPath, required this.full});
  final bool full;

  @override
  Future<int> writeArchiveCopy({
    required String relativePath,
    required Uint8List bytes,
  }) async {
    throw ArchiveStorageException(
      full ? 'storage_full' : 'copy_failed',
      storageFull: full,
    );
  }
}

class _SkipDecodeValidator extends ImageValidator {
  const _SkipDecodeValidator();
  @override
  Future<bool> isReadableImage(Uint8List bytes) async => bytes.length > 20;
}

Future<void> _pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (int i = 0; i < 200; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 10));
    if (finder.evaluate().isNotEmpty) return;
  }
}

Directory _tempDir() {
  final Directory dir = Directory.systemTemp.createTempSync('resibobai_m05_');
  addTearDown(() {
    try {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    } catch (_) {
      // Windows may keep a handle briefly; temp cleanup is best effort.
    }
  });
  return dir;
}

File _writeSource(Directory dir, String name, List<int> bytes) {
  final File file = File('${dir.path}${Platform.pathSeparator}$name');
  file.writeAsBytesSync(bytes);
  return file;
}

void main() {
  group('Archive path safety and format detection', () {
    test('resolves valid relative paths inside the root', () {
      final String root = Directory.systemTemp.path;
      final String resolved = resolveArchivePath(root, 'images/a.png');
      expect(resolved, startsWith(root));
    });

    test('rejects traversal, absolute paths and drive paths', () {
      final String root = Directory.systemTemp.path;
      expect(() => resolveArchivePath(root, '../secret.txt'), throwsArgumentError);
      expect(() => resolveArchivePath(root, 'images/../../secret.txt'), throwsArgumentError);
      expect(() => resolveArchivePath(root, '/etc/passwd'), throwsArgumentError);
      expect(() => resolveArchivePath(root, r'images\..\x.png'), throwsArgumentError);
      expect(() => resolveArchivePath(root, r'C:\Windows\x.png'), throwsArgumentError);
      expect(() => resolveArchivePath(root, ''), throwsArgumentError);
      expect(() => resolveArchivePath(root, 'images//x.png'), throwsArgumentError);
    });

    test('detects PNG and JPEG magic bytes only', () {
      expect(detectImageExtension(_png), 'png');
      expect(detectImageExtension(<int>[0xFF, 0xD8, 0xFF, 0xE0]), 'jpg');
      expect(detectImageExtension(utf8.encode('not an image')), isNull);
      expect(detectImageExtension(<int>[]), isNull);
    });
  });

  group('ArchiveStorageService', () {
    test('writes original bytes atomically with no temp file left', () async {
      final Directory dir = _tempDir();
      final ArchiveStorageService storage = ArchiveStorageService(
        rootPath: '${dir.path}/archive',
      );
      await storage.ensureDirectories();
      final String relative = await storage.allocateRelativePath('png');
      expect(relative, startsWith('images/'));
      final int size = await storage.writeArchiveCopy(
        relativePath: relative,
        bytes: _png,
      );
      expect(size, _png.length);
      expect(await storage.exists(relative), isTrue);
      expect(await storage.readArchiveBytes(relative), _png);
      final Iterable<FileSystemEntity> temps = Directory(storage.imagesDirectory)
          .listSync()
          .where((e) => e.path.endsWith('.tmp'));
      expect(temps, isEmpty);
    });

    test('refuses duplicate destination and deletes outside archive', () async {
      final Directory dir = _tempDir();
      final ArchiveStorageService storage = ArchiveStorageService(
        rootPath: '${dir.path}/archive',
      );
      await storage.ensureDirectories();
      final String relative = await storage.allocateRelativePath('png');
      await storage.writeArchiveCopy(relativePath: relative, bytes: _png);
      await expectLater(
        storage.writeArchiveCopy(relativePath: relative, bytes: _png),
        throwsA(isA<ArchiveStorageException>()),
      );
      await expectLater(
        storage.deleteArchiveFile('outside.png'),
        throwsArgumentError,
      );
      await expectLater(
        storage.deleteArchiveFile('../escape.png'),
        throwsArgumentError,
      );
      // Missing managed file is not an error.
      await storage.deleteArchiveFile('images/missing.png');
      await storage.deleteArchiveFile(relative);
      expect(await storage.exists(relative), isFalse);
    });

    test('cleans temp files and measures usage', () async {
      final Directory dir = _tempDir();
      final ArchiveStorageService storage = ArchiveStorageService(
        rootPath: '${dir.path}/archive',
      );
      await storage.ensureDirectories();
      final String relative = await storage.allocateRelativePath('png');
      await storage.writeArchiveCopy(relativePath: relative, bytes: _png);
      final File temp = File(
        '${storage.imagesDirectory}${Platform.pathSeparator}partial.png.tmp',
      )..writeAsBytesSync(<int>[1, 2, 3]);
      expect(await storage.usageBytes(), _png.length + 3);
      expect(await storage.cleanupTempFiles(), 1);
      expect(temp.existsSync(), isFalse);
    });
  });

  group('ImportService', () {
    late Directory dir;
    late ArchiveStorageService storage;
    late File validSource;
    late File invalidSource;
    late FakeScreenshotRepository repo;

    setUp(() async {
      dir = _tempDir();
      storage = ArchiveStorageService(rootPath: '${dir.path}/archive');
      await storage.ensureDirectories();
      validSource = _writeSource(dir, 'receipt 01.png', _png);
      invalidSource = _writeSource(dir, 'notes.txt', utf8.encode('hello'));
      repo = FakeScreenshotRepository();
    });

    ImportService serviceWith(ImagePickerPort picker, {ArchiveStorageService? storageOverride}) {
      return ImportService(
        repository: repo,
        storage: storageOverride ?? storage,
        picker: picker,
        validator: const _SkipDecodeValidator(),
      );
    }

    test('cancellation returns null and creates no rows or files', () async {
      final ImportService service = serviceWith(_ScriptedPicker());
      expect(await service.pickAndImport(), isNull);
      expect(repo.rows, isEmpty);
      expect(await storage.listRelativeFiles(), isEmpty);
    });

    test('valid PNG is saved as a ready record and original is preserved', () async {
      final ImportService service = serviceWith(
        _ScriptedPicker(picked: <PickedImage>[
          PickedImage(sourcePath: validSource.path, name: 'receipt 01.png'),
        ]),
      );
      final ImportSummary? summary = await service.pickAndImport();
      expect(summary!.saved, 1);
      expect(summary.failed, 0);
      expect(repo.rows, hasLength(1));
      final Screenshot row = repo.rows.single;
      expect(row.lifecycleStatus, LifecycleStatus.ready);
      expect(row.ocrStatus, OcrStatus.pending);
      expect(row.originalFilename, 'receipt 01.png');
      expect(row.searchFilename, 'receipt 01.png');
      expect(row.imagePath, endsWith('.png'));
      expect(row.fileSizeBytes, _png.length);
      expect(await storage.exists(row.imagePath), isTrue);
      expect(validSource.existsSync(), isTrue);
      expect(validSource.readAsBytesSync(), _png);
    });

    test('unsupported and unreadable images fail without records', () async {
      final ImportService service = serviceWith(
        _ScriptedPicker(picked: <PickedImage>[
          PickedImage(sourcePath: invalidSource.path, name: 'notes.txt'),
          PickedImage(sourcePath: _writeSource(dir, 'bad.png', <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1]).path, name: 'bad.png'),
          PickedImage(sourcePath: '${dir.path}/missing.png', name: 'missing.png'),
        ]),
      );
      final ImportSummary? summary = await service.pickAndImport();
      expect(summary!.saved, 0);
      expect(summary.failed, 3);
      expect(
        summary.items.map((r) => r.failure).toList(),
        <ImportFailureCode>[
          ImportFailureCode.unsupportedFormat,
          ImportFailureCode.unreadableImage,
          ImportFailureCode.readFailed,
        ],
      );
      expect(repo.rows, isEmpty);
      expect(await storage.listRelativeFiles(), isEmpty);
    });

    test('real decoder rejects corrupt image bytes', () async {
      const ImageValidator validator = ImageValidator();
      expect(await validator.isReadableImage(_png), isTrue);
      expect(
        await validator.isReadableImage(Uint8List.fromList(<int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1])),
        isFalse,
      );
    });

    test('identical repeats in one batch are skipped as duplicates', () async {
      // Approved M18 contract supersedes the earlier M05 behavior where two
      // identical files produced two independent records.
      final ImportService service = serviceWith(
        _ScriptedPicker(picked: <PickedImage>[
          PickedImage(sourcePath: validSource.path, name: 'receipt 01.png'),
          PickedImage(sourcePath: validSource.path, name: 'receipt 01.png'),
        ]),
      );
      final ImportSummary? summary = await service.pickAndImport();
      expect(summary!.saved, 1);
      expect(summary.failed, 0);
      expect(summary.duplicates, 1);
      expect(summary.items[1].isDuplicate, isTrue);
      expect(repo.rows, hasLength(1));
      expect(await storage.listRelativeFiles(), hasLength(1));
      expect(validSource.existsSync(), isTrue);
    });

    test('copy failure removes incomplete row and shows no success', () async {
      final _FailingStorage failing = _FailingStorage(
        rootPath: '${dir.path}/archive',
        full: false,
      );
      final ImportService service = serviceWith(
        _ScriptedPicker(picked: <PickedImage>[
          PickedImage(sourcePath: validSource.path, name: 'receipt 01.png'),
        ]),
        storageOverride: failing,
      );
      final ImportSummary? summary = await service.pickAndImport();
      expect(summary!.saved, 0);
      expect(summary.failed, 1);
      expect(summary.items.single.failure, ImportFailureCode.copyFailed);
      expect(repo.rows, isEmpty);
    });

    test('storage-full failure is reported distinctly', () async {
      final _FailingStorage failing = _FailingStorage(
        rootPath: '${dir.path}/archive',
        full: true,
      );
      final ImportService service = serviceWith(
        _ScriptedPicker(picked: <PickedImage>[
          PickedImage(sourcePath: validSource.path, name: 'receipt 01.png'),
        ]),
        storageOverride: failing,
      );
      final ImportSummary? summary = await service.pickAndImport();
      expect(summary!.items.single.failure, ImportFailureCode.storageFull);
      expect(repo.rows, isEmpty);
    });

    test('lost Android picker data follows the same pipeline', () async {
      final ImportService service = serviceWith(
        _ScriptedPicker(lost: <PickedImage>[
          PickedImage(sourcePath: validSource.path, name: 'recovered.png'),
        ]),
      );
      final ImportSummary? summary = await service.recoverLost();
      expect(summary!.saved, 1);
      expect(repo.rows.single.originalFilename, 'recovered.png');
    });
  });

  group('Startup reconciliation', () {
    test('promotes complete imports, removes incomplete ones and reports unknown files', () async {
      final Directory dir = _tempDir();
      final ArchiveStorageService storage = ArchiveStorageService(
        rootPath: '${dir.path}/archive',
      );
      await storage.ensureDirectories();
      DateTime t(int min) => DateTime.utc(2026, 1, 1, 0, min);

      // Complete importing row with valid file.
      final String goodRel = await storage.allocateRelativePath('png');
      await storage.writeArchiveCopy(relativePath: goodRel, bytes: _png);
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final int goodId = await repo.createImporting(
        imagePath: goodRel,
        originalFilename: 'good.png',
        importedAt: t(1),
      );
      // Importing row with no file.
      final int missingId = await repo.createImporting(
        imagePath: 'images/missing.png',
        originalFilename: 'missing.png',
        importedAt: t(2),
      );
      // Importing row with corrupt file.
      final String badRel = 'images/bad.png';
      File('${storage.imagesDirectory}${Platform.pathSeparator}bad.png')
          .writeAsBytesSync(<int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1]);
      final int badId = await repo.createImporting(
        imagePath: badRel,
        originalFilename: 'bad.png',
        importedAt: t(3),
      );
      // Deleting row with file.
      final String delRel = await storage.allocateRelativePath('png');
      await storage.writeArchiveCopy(relativePath: delRel, bytes: _png);
      final int delId = await repo.createImporting(
        imagePath: delRel,
        originalFilename: 'del.png',
        importedAt: t(4),
      );
      await repo.markReady(delId, _png.length, t(4));
      await repo.markDeleting(delId, t(5));
      // Unknown file and temp file.
      File('${storage.imagesDirectory}${Platform.pathSeparator}unknown.png')
          .writeAsBytesSync(_png);
      File('${storage.imagesDirectory}${Platform.pathSeparator}x.png.tmp')
          .writeAsBytesSync(<int>[1]);

      final StartupReconciler reconciler = StartupReconciler(
        repository: repo,
        storage: storage,
        validator: const _SkipDecodeValidator(),
      );
      final StartupReconcileReport report = await reconciler.run();

      expect(report.promotedImports, 1);
      expect(report.removedIncomplete, 2);
      expect(report.completedDeletions, 1);
      expect(report.removedTempFiles, 1);
      expect(report.unknownFiles, <String>['images/unknown.png']);
      final Screenshot? promoted = await repo.getById(goodId);
      expect(promoted!.lifecycleStatus, LifecycleStatus.ready);
      expect(promoted.fileSizeBytes, _png.length);
      expect(await repo.getById(missingId), isNull);
      expect(await repo.getById(badId), isNull);
      expect(await repo.getById(delId), isNull);
      expect(File('${storage.rootPath}${Platform.pathSeparator}$delRel').existsSync(), isFalse);
      expect(File('${storage.imagesDirectory}${Platform.pathSeparator}unknown.png').existsSync(), isTrue);
    });
  });

  group('Import progress UI', () {
    testWidgets('successful import shows real counts and closes', (tester) async {
      final Directory dir = _tempDir();
      final File source = _writeSource(dir, 'receipt 01.png', _png);
      final ArchiveStorageService storage = ArchiveStorageService(
        rootPath: '${dir.path}/archive',
      );
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final ImagePickerPort picker = _ScriptedPicker(picked: <PickedImage>[
        PickedImage(sourcePath: source.path, name: 'receipt 01.png'),
      ]);
      final ImportController controller = ImportController(
        service: ImportService(
          repository: repo,
          storage: storage,
          picker: picker,
          validator: const _SkipDecodeValidator(),
        ),
      );
      final deps = await buildTestDependencies(
        screenshots: repo,
        storage: storage,
        picker: picker,
        importController: controller,
      );
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();

      await tester.tap(find.text(AppStrings.importScreenshots).first);
      await tester.pump();
      await _pumpUntilFound(tester, find.text(AppStrings.importSuccess));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text(AppStrings.importSuccess), findsOneWidget);
      expect(find.text('Saved: 1 · Failed: 0'), findsOneWidget);
      expect(repo.rows, hasLength(1));

      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.homeHeadline), findsOneWidget);
    });

    testWidgets('picker cancel returns without changes', (tester) async {
      final Directory dir = _tempDir();
      final ArchiveStorageService storage = ArchiveStorageService(
        rootPath: '${dir.path}/archive',
      );
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final deps = await buildTestDependencies(
        screenshots: repo,
        storage: storage,
        picker: _ScriptedPicker(),
      );
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.importScreenshots).first);
      await tester.pump();
      for (int i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 10));
      }
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.homeHeadline), findsOneWidget);
      expect(repo.rows, isEmpty);
    });

    testWidgets('partial import lists failed item and honest counts', (tester) async {
      final Directory dir = _tempDir();
      final File good = _writeSource(dir, 'good.png', _png);
      final File bad = _writeSource(
        dir,
        'not-an-image.txt',
        utf8.encode('hello'),
      );
      final ArchiveStorageService storage = ArchiveStorageService(
        rootPath: '${dir.path}/archive',
      );
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final ImagePickerPort picker = _ScriptedPicker(picked: <PickedImage>[
        PickedImage(sourcePath: good.path, name: 'good.png'),
        PickedImage(sourcePath: bad.path, name: 'not-an-image.txt'),
      ]);
      final ImportController controller = ImportController(
        service: ImportService(
          repository: repo,
          storage: storage,
          picker: picker,
          validator: const _SkipDecodeValidator(),
        ),
      );
      final deps = await buildTestDependencies(
        screenshots: repo,
        storage: storage,
        picker: picker,
        importController: controller,
      );
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.importScreenshots).first);
      await tester.pump();
      await _pumpUntilFound(tester, find.text(AppStrings.partialImport));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text(AppStrings.partialImport), findsOneWidget);
      expect(find.text('Saved: 1 · Failed: 1'), findsOneWidget);
      expect(find.text('not-an-image.txt'), findsOneWidget);
      expect(repo.rows, hasLength(1));
    });
  });
}
