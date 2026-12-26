import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show LicenseEntry, LicenseParagraph, LicenseRegistry;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/app/app_dependencies.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/utils/byte_format.dart';
import 'package:resibobai/core/utils/license_registry.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/data/services/archive_storage_service.dart';
import 'package:resibobai/data/services/deletion_service.dart';
import 'package:resibobai/data/services/share_port.dart';
import 'package:resibobai/data/services/startup_reconciler.dart';
import 'package:resibobai/ui/screenshot_details/details_screen.dart';
import 'package:resibobai/ui/settings/settings_screen.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

final List<int> _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);

const String _rawOcr = '  Amount: ₱85.00\nGCash\nTransaction successful  ';

Screenshot _shot({
  required int id,
  String? filename,
  String ocrText = '',
  OcrStatus status = OcrStatus.recognized,
  int size = 100,
}) {
  final String name = filename ?? 'shot_$id.png';
  return Screenshot(
    id: id,
    imagePath: 'images/$name',
    originalFilename: name,
    categoryId: Category.othersId,
    categorySource: CategorySource.automatic,
    ocrText: ocrText,
    searchText: normalizeText(ocrText),
    ocrStatus: status,
    ocrErrorCode: null,
    ocrAttempts: 1,
    importedAt: DateTime.utc(2026, 2, 1, 0, id),
    updatedAt: DateTime.utc(2026, 2, 1, 0, id),
    fileSizeBytes: size,
    lifecycleStatus: LifecycleStatus.ready,
    searchFilename: normalizeFilename(name),
  );
}

class _FakeSharePort implements SharePort {
  final List<String> shared = <String>[];
  bool fail = false;

  @override
  Future<void> shareFiles({required List<String> absolutePaths}) async {
    shared.addAll(absolutePaths);
  }

  @override
  Future<void> shareFile({required String absolutePath}) async {
    if (fail) throw Exception('share sheet unavailable');
    shared.add(absolutePath);
  }
}

class _ScriptedDeletionService extends ScreenshotDeletionService {
  _ScriptedDeletionService({
    required super.repository,
    required super.storage,
    required this.result,
  });

  final DeleteResult result;
  int calls = 0;

  @override
  Future<DeleteResult> deleteById(int id) async {
    calls++;
    if (result == DeleteResult.deleted) {
      await repository.removeRecord(id);
    }
    return result;
  }
}

class _FailingDeleteStorage extends ArchiveStorageService {
  _FailingDeleteStorage({required super.rootPath});

  @override
  Future<void> deleteArchiveFile(String relativePath) async {
    throw const FileSystemException('delete failed');
  }
}

class _StorageErrorRepository extends FakeScreenshotRepository {
  _StorageErrorRepository();

  @override
  Future<int> archiveBytesSum() async => throw StateError('db busy');
}

Directory _tempDir() {
  final Directory dir = Directory.systemTemp.createTempSync('resibobai_m10_');
  addTearDown(() {
    try {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    } catch (_) {}
  });
  return dir;
}

void main() {
  group('Deletion service', () {
    late Directory dir;
    late ArchiveStorageService storage;
    late FakeScreenshotRepository repo;

    setUp(() {
      dir = _tempDir();
      storage = ArchiveStorageService(rootPath: '${dir.path}/archive');
      repo = FakeScreenshotRepository();
    });

    Future<(File archive, File original)> seed() async {
      // Original "gallery" file outside the app archive.
      final File original = File('${dir.path}/gallery_original.png')
        ..writeAsBytesSync(_png);
      final File archive = File(storage.absolutePathFor('images/shot.png'));
      archive.parent.createSync(recursive: true);
      archive.writeAsBytesSync(_png);
      final int id = await repo.createImporting(
        imagePath: 'images/shot.png',
        originalFilename: 'shot.png',
        importedAt: DateTime.utc(2026, 2, 1),
      );
      await repo.markReady(id, _png.length, DateTime.utc(2026, 2, 1));
      return (archive, original);
    }

    test('deletes row and archive file only; original file stays', () async {
      final (File archive, File original) = await seed();
      final ScreenshotDeletionService service = ScreenshotDeletionService(
        repository: repo,
        storage: storage,
      );
      expect(await service.deleteById(1), DeleteResult.deleted);
      expect(await repo.getById(1), isNull);
      expect(archive.existsSync(), isFalse);
      expect(original.existsSync(), isTrue);
      expect(original.readAsBytesSync(), _png);
    });

    test('missing archive file still removes the row', () async {
      final (File archive, _) = await seed();
      archive.deleteSync();
      final ScreenshotDeletionService service = ScreenshotDeletionService(
        repository: repo,
        storage: storage,
      );
      expect(await service.deleteById(1), DeleteResult.deleted);
      expect(await repo.getById(1), isNull);
    });

    test('file delete failure leaves deleting state for startup recovery', () async {
      final (File archive, _) = await seed();
      final _FailingDeleteStorage failing = _FailingDeleteStorage(
        rootPath: '${dir.path}/archive',
      );
      final ScreenshotDeletionService service = ScreenshotDeletionService(
        repository: repo,
        storage: failing,
      );
      expect(await service.deleteById(1), DeleteResult.failed);
      final Screenshot? row = await repo.getById(1);
      expect(row, isNotNull);
      expect(row!.lifecycleStatus, LifecycleStatus.deleting);
      expect(archive.existsSync(), isTrue);

      // Restart reconciliation resumes and completes the deletion.
      final StartupReconciler reconciler = StartupReconciler(
        repository: repo,
        storage: storage,
      );
      final StartupReconcileReport report = await reconciler.run();
      expect(report.completedDeletions, 1);
      expect(await repo.getById(1), isNull);
      expect(archive.existsSync(), isFalse);
    });

    test('importing rows are not deleted', () async {
      final int id = await repo.createImporting(
        imagePath: 'images/pending.png',
        originalFilename: 'pending.png',
        importedAt: DateTime.utc(2026, 2, 1),
      );
      final ScreenshotDeletionService service = ScreenshotDeletionService(
        repository: repo,
        storage: storage,
      );
      expect(await service.deleteById(id), DeleteResult.failed);
      expect(await repo.getById(id), isNotNull);
    });
  });

  group('Details archive actions', () {
    late Directory dir;
    late ArchiveStorageService storage;
    late FakeScreenshotRepository repo;
    late File archiveFile;
    late File originalFile;
    late _FakeSharePort share;
    String? clipboardText;
    bool failClipboard = false;

    setUp(() {
      dir = _tempDir();
      storage = ArchiveStorageService(rootPath: '${dir.path}/archive');
      originalFile = File('${dir.path}/original_source.png')
        ..writeAsBytesSync(_png);
      archiveFile = File(storage.absolutePathFor('images/receipt.png'));
      archiveFile.parent.createSync(recursive: true);
      archiveFile.writeAsBytesSync(_png);
      repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(id: 1, filename: 'receipt.png', ocrText: _rawOcr),
          _shot(id: 2, filename: 'notext.png', status: OcrStatus.noText),
        ],
      );
      share = _FakeSharePort();
      clipboardText = null;
      failClipboard = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (
            MethodCall call,
          ) async {
            if (call.method == 'Clipboard.setData') {
              if (failClipboard) throw PlatformException(code: 'denied');
              clipboardText = (call.arguments as Map)['text'] as String?;
              return null;
            }
            if (call.method == 'Clipboard.getData') {
              return <String, dynamic>{'text': clipboardText};
            }
            return null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    Future<AppDependencies> deps({ScreenshotDeletionService? delete}) async {
      return buildTestDependencies(
        screenshots: repo,
        storage: storage,
        sharePort: share,
        deletionService:
            delete ??
            ScreenshotDeletionService(repository: repo, storage: storage),
      );
    }

    testWidgets('copy places original OCR text on the clipboard', (
      tester,
    ) async {
      final AppDependencies dependencies = await deps();
      await tester.pumpWidget(
        MaterialApp(
          home: DetailsScreen(dependencies: dependencies, screenshotId: 1),
        ),
      );
      await tester.pumpAndSettle();
      for (int i = 0; i < 10 && find.text(AppStrings.copyText).evaluate().isEmpty; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pumpAndSettle();
      }
      final Finder copy = find.text(AppStrings.copyText);
      await tester.ensureVisible(copy);
      await tester.pumpAndSettle();
      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(clipboardText, _rawOcr);
      expect(find.text(AppStrings.textCopied), findsOneWidget);
    });

    testWidgets('copy failure shows honest feedback', (tester) async {
      failClipboard = true;
      final AppDependencies dependencies = await deps();
      await tester.pumpWidget(
        MaterialApp(
          home: DetailsScreen(dependencies: dependencies, screenshotId: 1),
        ),
      );
      await tester.pumpAndSettle();
      for (int i = 0; i < 10 && find.text(AppStrings.copyText).evaluate().isEmpty; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pumpAndSettle();
      }
      final Finder copy = find.text(AppStrings.copyText);
      await tester.ensureVisible(copy);
      await tester.pumpAndSettle();
      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(clipboardText, isNull);
      expect(find.text(AppStrings.copyFailed), findsOneWidget);
      expect(find.text(AppStrings.textCopied), findsNothing);
    });

    testWidgets('copy action is absent when there is no OCR text', (
      tester,
    ) async {
      final AppDependencies dependencies = await deps();
      await tester.pumpWidget(
        MaterialApp(
          home: DetailsScreen(dependencies: dependencies, screenshotId: 2),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.copyText), findsNothing);
    });

    testWidgets('share sends the archive file only on explicit action', (
      tester,
    ) async {
      final AppDependencies dependencies = await deps();
      await tester.pumpWidget(
        MaterialApp(
          home: DetailsScreen(dependencies: dependencies, screenshotId: 1),
        ),
      );
      await tester.pumpAndSettle();
      expect(share.shared, isEmpty);
      await tester.tap(find.byTooltip(AppStrings.share));
      await tester.pumpAndSettle();
      expect(share.shared, <String>[archiveFile.path]);
      expect(originalFile.existsSync(), isTrue);
      expect(archiveFile.existsSync(), isTrue);
    });

    testWidgets('share failure shows honest feedback', (tester) async {
      share.fail = true;
      final AppDependencies dependencies = await deps();
      await tester.pumpWidget(
        MaterialApp(
          home: DetailsScreen(dependencies: dependencies, screenshotId: 1),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(AppStrings.share));
      await tester.pumpAndSettle();
      expect(share.shared, isEmpty);
      expect(find.text(AppStrings.shareFailed), findsOneWidget);
    });

    testWidgets('delete confirmation cancel keeps the screenshot', (
      tester,
    ) async {
      final AppDependencies dependencies = await deps();
      await tester.pumpWidget(
        MaterialApp(
          home: DetailsScreen(dependencies: dependencies, screenshotId: 1),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(AppStrings.archiveActions));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.delete));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.deleteTitle), findsOneWidget);
      expect(find.text(AppStrings.deleteDialogMessage), findsOneWidget);
      await tester.tap(find.text(AppStrings.cancel));
      await tester.pumpAndSettle();
      expect(await repo.getById(1), isNotNull);
      expect(archiveFile.existsSync(), isTrue);
    });

    testWidgets('confirmed delete removes archive copy and returns', (
      tester,
    ) async {
      final _ScriptedDeletionService scripted = _ScriptedDeletionService(
        repository: repo,
        storage: storage,
        result: DeleteResult.deleted,
      );
      final AppDependencies dependencies = await deps(delete: scripted);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) => TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => DetailsScreen(
                      dependencies: dependencies,
                      screenshotId: 1,
                    ),
                  ),
                ),
                child: const Text('open details'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open details'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(AppStrings.archiveActions));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.delete));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, AppStrings.delete),
      );
      await tester.pumpAndSettle();
      expect(scripted.calls, 1);
      expect(await repo.getById(1), isNull);
      expect(originalFile.existsSync(), isTrue);
      expect(find.text('open details'), findsOneWidget);
      expect(find.text(AppStrings.deleteSuccess), findsOneWidget);
    });

    testWidgets('delete failure reports honestly and keeps the row', (
      tester,
    ) async {
      final ScreenshotDeletionService failing = ScreenshotDeletionService(
        repository: repo,
        storage: _FailingDeleteStorage(rootPath: '${dir.path}/archive'),
      );
      final AppDependencies dependencies = await deps(delete: failing);
      await tester.pumpWidget(
        MaterialApp(
          home: DetailsScreen(dependencies: dependencies, screenshotId: 1),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(AppStrings.archiveActions));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.delete));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, AppStrings.delete),
      );
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.deleteFailed), findsOneWidget);
      expect(await repo.getById(1), isNotNull);
      expect(archiveFile.existsSync(), isTrue);
    });
  });

  group('Settings: storage, privacy, OCR info, about and licenses', () {
    test('byte formatting is deterministic', () {
      expect(formatBytes(0), '0 B');
      expect(formatBytes(512), '512 B');
      expect(formatBytes(1024), '1.0 KB');
      expect(formatBytes(3072), '3.0 KB');
      expect(formatBytes(1024 * 1024), '1.0 MB');
    });

    test('bundled Manrope OFL license is registered locally', () async {
      registerBundledLicenses();
      final List<LicenseEntry> entries = await LicenseRegistry.licenses
          .where((LicenseEntry e) => e.packages.contains('Manrope'))
          .toList();
      expect(entries, isNotEmpty);
      final List<String> paragraphs = <String>[];
      for (final LicenseEntry entry in entries) {
        for (final LicenseParagraph p in entry.paragraphs) {
          paragraphs.add(p.text);
        }
      }
      expect(paragraphs.join(' '), contains('SIL OPEN FONT LICENSE'));
      expect(paragraphs.join(' '), contains('Manrope'));
    });

    testWidgets('settings shows real storage, privacy, OCR and about info', (
      tester,
    ) async {
      final FakeScreenshotRepository repo = FakeScreenshotRepository(
        initial: <Screenshot>[
          _shot(id: 1, size: 1024),
          _shot(id: 2, size: 2048),
        ],
      );
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(AppStrings.settings));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.archiveStorageUsed), findsOneWidget);
      expect(find.text('3.0 KB'), findsOneWidget);
      expect(find.text(AppStrings.savedScreenshots), findsOneWidget);
      expect(find.text('2'), findsWidgets);
      expect(find.text(AppStrings.privacySummary), findsOneWidget);
      expect(find.text(AppStrings.privacyPermissions), findsOneWidget);
      expect(find.text(AppStrings.privacyDeletion), findsOneWidget);
      expect(find.text(AppStrings.privacyUninstall), findsOneWidget);
      expect(find.text(AppStrings.privacyBackup), findsOneWidget);
      expect(find.text(AppStrings.privacyNetwork), findsOneWidget);
      expect(find.text(AppStrings.ocrInfo), findsOneWidget);
      expect(find.text(AppStrings.offlineNote), findsOneWidget);
      expect(find.text(AppStrings.aboutDescription), findsOneWidget);
      expect(find.text(AppStrings.appVersion), findsOneWidget);
      expect(find.text(AppStrings.tagline), findsOneWidget);
      expect(find.text(AppStrings.licensesTitle), findsOneWidget);
    });

    testWidgets('storage info failure shows unavailable message', (
      tester,
    ) async {
      final _StorageErrorRepository repo = _StorageErrorRepository();
      final deps = await buildTestDependencies(screenshots: repo);
      await tester.pumpWidget(
        MaterialApp(home: SettingsScreen(dependencies: deps)),
      );
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.storageUnavailable), findsOneWidget);
    });

    testWidgets('theme choice persists from settings', (tester) async {
      final FakeSettingsRepository settingsRepo = FakeSettingsRepository();
      final deps = await buildTestDependencies(
        settingsRepository: settingsRepo,
      );
      await tester.pumpWidget(
        MaterialApp(home: SettingsScreen(dependencies: deps)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.themeDark));
      await tester.pumpAndSettle();
      expect(settingsRepo.values[AppStrings.keyThemeMode], 'dark');
    });

    testWidgets('licenses page opens and lists bundled Manrope notice', (
      tester,
    ) async {
      registerBundledLicenses();
      final deps = await buildTestDependencies();
      await tester.pumpWidget(
        MaterialApp(home: SettingsScreen(dependencies: deps)),
      );
      await tester.pumpAndSettle();
      final Finder tile = find.text(AppStrings.licensesTitle);
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pump();
      for (int i = 0; i < 30 && find.byType(ListView).evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.byType(LicensePage), findsOneWidget);
      expect(find.text(AppStrings.appName), findsWidgets);
      expect(find.byType(ListView), findsWidgets);
      for (int i = 0;
          i < 30 && find.textContaining('Manrope').evaluate().isEmpty;
          i++) {
        await tester.drag(find.byType(ListView).last, const Offset(0, -300));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(find.textContaining('Manrope'), findsWidgets);
    });
  });
}
