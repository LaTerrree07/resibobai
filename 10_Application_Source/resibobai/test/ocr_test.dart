import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/data/services/archive_storage_service.dart';
import 'package:resibobai/data/services/categorizer.dart';
import 'package:resibobai/data/services/ocr_engine.dart';
import 'package:resibobai/data/services/ocr_queue.dart';
import 'package:resibobai/ui/screenshot_details/details_screen.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

final List<int> _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);

class _FakeEngine implements OcrEngine {
  _FakeEngine(this.handler, {this.delay = const Duration(milliseconds: 5)});

  Future<String> Function(String path) handler;
  final Duration delay;
  int calls = 0;
  int active = 0;
  int maxConcurrent = 0;
  bool closed = false;

  @override
  Future<String> recognizeText(String absolutePath) async {
    calls++;
    active++;
    if (active > maxConcurrent) maxConcurrent = active;
    try {
      if (delay > Duration.zero) {
        await Future<void>.delayed(delay);
      }
      return await handler(absolutePath);
    } finally {
      active--;
    }
  }

  @override
  Future<void> close() async {
    closed = true;
  }
}

CategoryRuleSet _rules() => CategoryRuleSet.fromJsonString(
  File('../../04_Architecture_and_Database/KEYWORD_DICTIONARY.json')
      .readAsStringSync(),
);

Directory _tempDir() {
  final Directory dir = Directory.systemTemp.createTempSync('resibobai_m07_');
  addTearDown(() {
    try {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    } catch (_) {}
  });
  return dir;
}

Future<void> _until(bool Function() condition) async {
  for (int i = 0; i < 400; i++) {
    if (condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail('Condition not reached in time');
}

void main() {
  late Directory dir;
  late ArchiveStorageService storage;
  late FakeScreenshotRepository repo;
  late DateTime now;

  setUp(() async {
    dir = _tempDir();
    storage = ArchiveStorageService(rootPath: '${dir.path}/archive');
    await storage.ensureDirectories();
    repo = FakeScreenshotRepository();
    now = DateTime.utc(2026, 3, 1, 12);
  });

  Future<Screenshot> addReady(
    FakeScreenshotRepository target, {
    required String filename,
    String? writeFilename,
  }) async {
    final int id = await target.createImporting(
      imagePath: 'images/$filename',
      originalFilename: filename,
      importedAt: now,
    );
    if (writeFilename != null) {
      final File file = File(storage.absolutePathFor('images/$filename'));
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(_png);
    }
    await target.markReady(id, _png.length, now);
    return (await target.getById(id))!;
  }

  OcrQueue queueWith(_FakeEngine engine) => OcrQueue(
    repository: repo,
    storage: storage,
    engine: engine,
    rules: _rules(),
    clock: () => now,
  );

  test('processes pending rows one at a time and applies rules', () async {
    final Screenshot receipt = await addReady(
      repo,
      filename: 'receipt.png',
      writeFilename: 'receipt.png',
    );
    final Screenshot chat = await addReady(
      repo,
      filename: 'chat.png',
      writeFilename: 'chat.png',
    );
    final Screenshot empty = await addReady(
      repo,
      filename: 'empty.png',
      writeFilename: 'empty.png',
    );
    final _FakeEngine engine = _FakeEngine((String path) async {
      if (path.endsWith('receipt.png')) {
        return 'GCash Payment\nTransaction successful\nReference number: R-1';
      }
      if (path.endsWith('chat.png')) {
        return 'Message delivered\nReply sent\nSeen';
      }
      return '   \n  ';
    });
    final OcrQueue queue = queueWith(engine);
    await queue.start();
    await _until(() {
      final List<Screenshot> rows = repo.rows;
      return rows.every(
        (s) =>
            s.ocrStatus == OcrStatus.recognized ||
            s.ocrStatus == OcrStatus.noText,
      );
    });
    await queue.dispose();
    expect(engine.maxConcurrent, 1);
    expect(engine.closed, isTrue);

    final Screenshot r = (await repo.getById(receipt.id))!;
    expect(r.ocrStatus, OcrStatus.recognized);
    expect(r.ocrAttempts, 1);
    expect(r.ocrErrorCode, isNull);
    expect(r.ocrText, contains('GCash Payment\nTransaction successful'));
    expect(r.searchText, normalizeText(r.ocrText));
    expect(r.categoryId, Category.receiptsId);
    expect(r.categorySource, CategorySource.automatic);

    final Screenshot c = (await repo.getById(chat.id))!;
    expect(c.categoryId, Category.chatsId);

    final Screenshot e = (await repo.getById(empty.id))!;
    expect(e.ocrStatus, OcrStatus.noText);
    expect(e.ocrText, '');
    expect(e.searchText, '');
    expect(e.categoryId, Category.othersId);
    expect(e.ocrErrorCode, isNull);
  });

  test('recognition failure is sanitized and not auto-retried', () async {
    final Screenshot row = await addReady(
      repo,
      filename: 'fail.png',
      writeFilename: 'fail.png',
    );
    final _FakeEngine engine = _FakeEngine((String path) async {
      throw StateError('native crash: /private/path/fail.png');
    });
    final OcrQueue queue = queueWith(engine);
    await queue.start();
    await _until(
      () => repo.rows.single.ocrStatus == OcrStatus.failed,
    );
    final Screenshot failed = (await repo.getById(row.id))!;
    expect(failed.ocrErrorCode, 'ocr_failed');
    expect(failed.ocrErrorCode, isNot(contains('/private')));
    expect(failed.ocrAttempts, 1);
    // Requesting another drain does not retry a failed row.
    queue.requestDrain();
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(engine.calls, 1);
    await queue.dispose();
  });

  test('explicit retry succeeds and preserves manual category', () async {
    final Screenshot row = await addReady(
      repo,
      filename: 'retry.png',
      writeFilename: 'retry.png',
    );
    bool fail = true;
    final _FakeEngine engine = _FakeEngine((String path) async {
      if (fail) throw Exception('recognition failed');
      return 'Transaction successful payment GCash';
    });
    final OcrQueue queue = queueWith(engine);
    await queue.start();
    await _until(() => repo.rows.single.ocrStatus == OcrStatus.failed);
    await repo.updateCategory(row.id, Category.notesId, manual: true);
    fail = false;
    expect(await queue.retry(row.id), isTrue);
    await _until(() => repo.rows.single.ocrStatus == OcrStatus.recognized);
    final Screenshot done = (await repo.getById(row.id))!;
    expect(done.ocrText, 'Transaction successful payment GCash');
    expect(done.categoryId, Category.notesId, reason: 'Manual category wins');
    await queue.dispose();
  });

  test('retry failure keeps previous recognized text searchable', () async {
    final Screenshot row = await addReady(
      repo,
      filename: 'prev.png',
      writeFilename: 'prev.png',
    );
    // Simulate a row with earlier successful text that is retried and fails.
    await repo.claimForOcr(row.id, now);
    await repo.completeOcr(
      id: row.id,
      rawText: 'Old Receipt Text',
      normalizedText: normalizeText('Old Receipt Text'),
      categoryId: Category.receiptsId,
      updatedAt: now,
    );
    final Screenshot before = (await repo.getById(row.id))!;
    repo.addForTest(
      before.copyWith(
        ocrStatus: OcrStatus.pending,
        categorySource: CategorySource.manual,
        categoryId: Category.notesId,
      ),
    );
    final _FakeEngine engine = _FakeEngine((String path) async {
      throw Exception('retry failed');
    });
    final OcrQueue queue = queueWith(engine);
    await queue.start();
    await _until(() => repo.rows.single.ocrStatus == OcrStatus.failed);
    final Screenshot failed = (await repo.getById(row.id))!;
    expect(failed.ocrStatus, OcrStatus.failed);
    expect(failed.ocrText, 'Old Receipt Text');
    expect(failed.categoryId, Category.notesId);
    final List<Screenshot> found = await repo.searchReady(
      normalizedQuery: 'old receipt',
      sort: LibrarySortOrder.newestFirst,
      limit: 30,
      offset: 0,
    );
    expect(found.map((s) => s.id), contains(row.id));
    await queue.dispose();
  });

  test('start resets interrupted processing rows to pending', () async {
    final Screenshot row = await addReady(
      repo,
      filename: 'interrupted.png',
      writeFilename: 'interrupted.png',
    );
    await repo.claimForOcr(row.id, now);
    expect((await repo.getById(row.id))!.ocrStatus, OcrStatus.processing);
    final _FakeEngine engine = _FakeEngine(
      (String path) async => 'Assignment deadline lecture',
    );
    final OcrQueue queue = queueWith(engine);
    await queue.start();
    await _until(() => repo.rows.single.ocrStatus == OcrStatus.recognized);
    final Screenshot done = (await repo.getById(row.id))!;
    expect(done.categoryId, Category.workStudyId);
    expect(done.ocrAttempts, 2);
    await queue.dispose();
  });

  test('missing archive file fails honestly without calling engine', () async {
    final Screenshot row = await addReady(repo, filename: 'gone.png');
    final _FakeEngine engine = _FakeEngine((String path) async => 'text');
    final OcrQueue queue = queueWith(engine);
    await queue.start();
    await _until(() => repo.rows.single.ocrStatus == OcrStatus.failed);
    final Screenshot failed = (await repo.getById(row.id))!;
    expect(failed.ocrErrorCode, 'image_missing');
    expect(engine.calls, 0);
    expect(failed.lifecycleStatus, LifecycleStatus.ready);
    await queue.dispose();
  });

  test('late OCR result is not committed after row starts deleting', () async {
    final Screenshot row = await addReady(
      repo,
      filename: 'late.png',
      writeFilename: 'late.png',
    );
    final _FakeEngine engine = _FakeEngine((String path) async {
      await repo.markDeleting(row.id, now);
      return 'Transaction successful payment';
    });
    final OcrQueue queue = queueWith(engine);
    await queue.start();
    await _until(() => repo.rows.single.lifecycleStatus == LifecycleStatus.deleting);
    await Future<void>.delayed(const Duration(milliseconds: 40));
    final Screenshot late = (await repo.getById(row.id))!;
    expect(late.ocrText, '');
    expect(late.ocrStatus, isNot(OcrStatus.recognized));
    await queue.dispose();
  });

  testWidgets('failed details screen offers retry and recovers', (tester) async {
    final Directory temp = _tempDir();
    final ArchiveStorageService testStorage = ArchiveStorageService(
      rootPath: '${temp.path}/archive',
    );
    final File file = File(testStorage.absolutePathFor('images/retry.png'));
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(_png);
    final FakeScreenshotRepository testRepo = FakeScreenshotRepository();
    final int id = await testRepo.createImporting(
      imagePath: 'images/retry.png',
      originalFilename: 'retry.png',
      importedAt: DateTime.utc(2026, 3, 2),
    );
    await testRepo.markReady(id, _png.length, DateTime.utc(2026, 3, 2));
    testRepo.addForTest(
      (await testRepo.getById(id))!.copyWith(
        ocrStatus: OcrStatus.failed,
        ocrErrorCode: 'ocr_failed',
      ),
    );
    final _FakeEngine engine = _FakeEngine(
      (String path) async => 'Meeting notes\nDeadline reminder',
      delay: Duration.zero,
    );
    final OcrQueue queue = OcrQueue(
      repository: testRepo,
      storage: testStorage,
      engine: engine,
      rules: _rules(),
    );
    final deps = await buildTestDependencies(
      screenshots: testRepo,
      storage: testStorage,
      ocrQueue: queue,
    );
    await tester.pumpWidget(
      MaterialApp(home: DetailsScreen(dependencies: deps, screenshotId: id)),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(AppStrings.retryOcr),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.ocrError), findsOneWidget);
    expect(find.text(AppStrings.retryOcr), findsOneWidget);
    await tester.ensureVisible(find.text(AppStrings.retryOcr));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.retryOcr));
    await tester.pump();
    for (int i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 10));
      if (testRepo.rows.firstWhere((s) => s.id == id).ocrStatus ==
          OcrStatus.recognized) {
        break;
      }
    }
    await tester.pump(const Duration(milliseconds: 100));
    final Screenshot done = (await testRepo.getById(id))!;
    expect(done.ocrStatus, OcrStatus.recognized);
    await tester.scrollUntilVisible(
      find.text('Meeting notes\nDeadline reminder'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Meeting notes\nDeadline reminder'), findsOneWidget);
    await queue.dispose();
  });
}
