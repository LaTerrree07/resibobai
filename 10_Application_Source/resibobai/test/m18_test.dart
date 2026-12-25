import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/app/import_controller.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/import_models.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/repositories/picker_port.dart';
import 'package:resibobai/data/services/archive_storage_service.dart';
import 'package:resibobai/data/services/duplicate_detector.dart';
import 'package:resibobai/data/services/image_validator.dart';
import 'package:resibobai/data/services/import_service.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

Uint8List _image(int marker, {int length = 120}) {
  final List<int> bytes = <int>[
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  ];
  while (bytes.length < length) {
    bytes.add(marker);
  }
  return Uint8List.fromList(bytes.take(length).toList());
}

class _SkipDecodeValidator extends ImageValidator {
  const _SkipDecodeValidator();
  @override
  Future<bool> isReadableImage(Uint8List bytes) async => bytes.length > 20;
}

class _ScriptedPicker implements ImagePickerPort {
  _ScriptedPicker(this.picked);
  final List<PickedImage> picked;

  @override
  Future<List<PickedImage>> pickImages() async => picked;

  @override
  Future<List<PickedImage>> retrieveLostImages() async => const <PickedImage>[];
}

Directory _tempDir() {
  final Directory dir = Directory.systemTemp.createTempSync('resibobai_m18_');
  addTearDown(() {
    try {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    } catch (_) {}
  });
  return dir;
}

File _write(Directory dir, String name, Uint8List bytes) {
  final File file = File('${dir.path}${Platform.pathSeparator}$name');
  file.writeAsBytesSync(bytes);
  return file;
}

Screenshot _row(
  int id, {
  required String path,
  required int size,
  String? hash,
}) => Screenshot(
  id: id,
  imagePath: path,
  originalFilename: 'legacy_$id.png',
  categoryId: 6,
  categorySource: CategorySource.automatic,
  ocrText: '',
  searchText: '',
  ocrStatus: OcrStatus.pending,
  ocrErrorCode: null,
  ocrAttempts: 0,
  importedAt: DateTime.utc(2026, 2, 1, 8, id),
  updatedAt: DateTime.utc(2026, 2, 1, 8, id),
  fileSizeBytes: size,
  lifecycleStatus: LifecycleStatus.ready,
  searchFilename: normalizeFilename('legacy_$id.png'),
  contentSha256: hash,
);

Future<void> _pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (int i = 0; i < 200; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 10));
    if (finder.evaluate().isNotEmpty) return;
  }
}

void main() {
  group('Exact duplicate import detection', () {
    late Directory dir;
    late ArchiveStorageService storage;
    late FakeScreenshotRepository repo;

    ImportService serviceFor(List<PickedImage> picked) => ImportService(
      repository: repo,
      storage: storage,
      picker: _ScriptedPicker(picked),
      validator: const _SkipDecodeValidator(),
    );

    setUp(() async {
      dir = _tempDir();
      storage = ArchiveStorageService(rootPath: '${dir.path}/archive');
      await storage.ensureDirectories();
      repo = FakeScreenshotRepository();
    });

    test('same bytes with different names: second in batch is skipped', () async {
      final Uint8List bytes = _image(1);
      final File a = _write(dir, 'a.png', bytes);
      final File b = _write(dir, 'b.png', bytes);
      final ImportSummary? summary = await serviceFor(<PickedImage>[
        PickedImage(sourcePath: a.path, name: 'one.png'),
        PickedImage(sourcePath: b.path, name: 'two.png'),
      ]).pickAndImport();
      expect(summary!.saved, 1);
      expect(summary.failed, 0);
      expect(summary.duplicates, 1);
      expect(summary.total, 2);
      expect(summary.items[0].succeeded, isTrue);
      expect(summary.items[1].isDuplicate, isTrue);
      expect(summary.items[1].duplicateOfId, summary.items[0].id);
      expect(repo.rows.length, 1);
      expect((await storage.listRelativeFiles()).length, 1);
      expect(repo.rows.single.contentSha256, sha256.convert(bytes).toString());

      // Repeat import of the same bytes is skipped with no new row or file.
      final ImportSummary? repeat = await serviceFor(<PickedImage>[
        PickedImage(sourcePath: a.path, name: 'again.png'),
      ]).pickAndImport();
      expect(repeat!.saved, 0);
      expect(repeat.duplicates, 1);
      expect(repo.rows.length, 1);
      expect((await storage.listRelativeFiles()).length, 1);
    });

    test('same filename with different bytes imports both', () async {
      final File a = _write(dir, 'first_same.png', _image(1));
      final File b = _write(dir, 'second_same.png', _image(2));
      final ImportSummary? summary = await serviceFor(<PickedImage>[
        PickedImage(sourcePath: a.path, name: 'same.png'),
        PickedImage(sourcePath: b.path, name: 'same.png'),
      ]).pickAndImport();
      expect(summary!.saved, 2);
      expect(summary.duplicates, 0);
      expect(repo.rows.length, 2);
      expect(
        repo.rows.map((Screenshot s) => s.contentSha256).toSet().length,
        2,
      );
      expect((await storage.listRelativeFiles()).length, 2);
    });

    test('legacy null-hash candidate is verified byte-for-byte', () async {
      final Uint8List bytes = _image(3);
      final String relative = 'images/legacy.png';
      final File legacy = File(storage.absolutePathFor(relative));
      legacy.parent.createSync(recursive: true);
      legacy.writeAsBytesSync(bytes);
      repo.addForTest(
        _row(1, path: relative, size: bytes.length, hash: null),
      );
      final File source = _write(dir, 'new.png', bytes);
      final ImportSummary? summary = await serviceFor(<PickedImage>[
        PickedImage(sourcePath: source.path, name: 'new.png'),
      ]).pickAndImport();
      expect(summary!.saved, 0);
      expect(summary.duplicates, 1);
      expect(summary.items.single.duplicateOfId, 1);
      expect(repo.rows.length, 1);
    });

    test('missing or different legacy candidate does not block import', () async {
      final Uint8List bytes = _image(4);
      repo.addForTest(
        _row(1, path: 'images/missing.png', size: bytes.length, hash: null),
      );
      final File source = _write(dir, 'new.png', bytes);
      final ImportSummary? summary = await serviceFor(<PickedImage>[
        PickedImage(sourcePath: source.path, name: 'new.png'),
      ]).pickAndImport();
      expect(summary!.saved, 1);
      expect(summary.duplicates, 0);
      expect(repo.rows.length, 2);
    });

    test('simulated hash collision is rejected by byte comparison', () async {
      final Uint8List sameSizeDifferent = _image(5);
      final Uint8List candidateBytes = _image(6);
      final String relative = 'images/collision.png';
      final File candidateFile = File(storage.absolutePathFor(relative));
      candidateFile.parent.createSync(recursive: true);
      candidateFile.writeAsBytesSync(candidateBytes);
      repo.addForTest(
        _row(
          1,
          path: relative,
          size: sameSizeDifferent.length,
          hash: sha256.convert(sameSizeDifferent).toString(),
        ),
      );
      final File source = _write(dir, 'new.png', sameSizeDifferent);
      final ImportSummary? summary = await serviceFor(<PickedImage>[
        PickedImage(sourcePath: source.path, name: 'new.png'),
      ]).pickAndImport();
      expect(summary!.saved, 1);
      expect(summary.duplicates, 0);
      expect(repo.rows.length, 2);
    });

    test('backfill hashes legacy files, skips missing, is resumable', () async {
      final Uint8List bytes = _image(7);
      final String relative = 'images/legacy_hash.png';
      final File file = File(storage.absolutePathFor(relative));
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(bytes);
      repo.addForTest(_row(1, path: relative, size: bytes.length));
      repo.addForTest(
        _row(2, path: 'images/missing_hash.png', size: bytes.length),
      );
      final HashBackfillService backfill = HashBackfillService(
        repository: repo,
        storage: storage,
        chunkSize: 1,
      );
      expect(await backfill.run(), 1);
      expect(
        (await repo.getById(1))!.contentSha256,
        sha256.convert(bytes).toString(),
      );
      expect((await repo.getById(2))!.contentSha256, isNull);
      expect(await backfill.run(), 0);
    });

    test('detector streams SHA-256 of managed files', () async {
      final DuplicateDetector detector = DuplicateDetector(
        repository: repo,
        storage: storage,
      );
      final Uint8List bytes = _image(8, length: 200000);
      final File file = File(storage.absolutePathFor('images/large.png'));
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(bytes);
      expect(
        await detector.hashManagedFile('images/large.png'),
        sha256.convert(bytes).toString(),
      );
      expect(detector.hashBytesStreamed(bytes), sha256.convert(bytes).toString());
    });
  });

  group('Duplicate import UI', () {
    testWidgets('shows accurate duplicate count and skipped item', (
      tester,
    ) async {
      final Directory dir = _tempDir();
      final File source = _write(dir, 'dup.png', _image(9));
      final ArchiveStorageService storage = ArchiveStorageService(
        rootPath: '${dir.path}/archive',
      );
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final ImagePickerPort picker = _ScriptedPicker(<PickedImage>[
        PickedImage(sourcePath: source.path, name: 'first.png'),
        PickedImage(sourcePath: source.path, name: 'second.png'),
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
      await _pumpUntilFound(
        tester,
        find.text(AppStrings.importSuccess),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        find.text('Saved: 1 · Failed: 0 · Duplicates skipped: 1'),
        findsOneWidget,
      );
      expect(find.text(AppStrings.duplicatesSkipped), findsOneWidget);
      expect(find.text('second.png'), findsOneWidget);
      expect(find.text(AppStrings.duplicateSkippedReason), findsOneWidget);
      expect(repo.rows.length, 1);
    });
  });
}
