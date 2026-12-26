import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resibobai/app/app.dart';
import 'package:resibobai/core/constants/app_strings.dart';
import 'package:resibobai/core/theme/app_theme.dart';
import 'package:resibobai/core/utils/text_normalizer.dart';
import 'package:resibobai/data/models/app_enums.dart';
import 'package:resibobai/data/models/folder_models.dart';
import 'package:resibobai/data/models/screenshot.dart';
import 'package:resibobai/data/models/settings_models.dart';
import 'package:resibobai/ui/core/widgets/app_widgets.dart';
import 'package:resibobai/ui/core/widgets/folder_picker_sheet.dart';
import 'package:resibobai/ui/screenshot_details/details_screen.dart';

import 'support/fake_repository.dart';
import 'support/test_app.dart';

Screenshot _shot(int id, {int? folderId, String? filename}) {
  final String name = filename ?? 'shot_$id.png';
  return Screenshot(
    id: id,
    imagePath: 'images/$name',
    originalFilename: name,
    categoryId: Category.othersId,
    categorySource: CategorySource.manual,
    folderId: folderId,
    ocrText: 'synthetic text $id',
    searchText: normalizeText('synthetic text $id'),
    ocrStatus: OcrStatus.recognized,
    ocrErrorCode: null,
    ocrAttempts: 1,
    importedAt: DateTime.utc(2026, 5, 1, 8, id),
    updatedAt: DateTime.utc(2026, 5, 1, 8, id),
    fileSizeBytes: 128,
    lifecycleStatus: LifecycleStatus.ready,
    searchFilename: normalizeFilename(name),
  );
}

Future<void> _openFolders(WidgetTester tester) async {
  await tester.tap(find.text('Library'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey<String>('library-view-folders')));
  await tester.pumpAndSettle();
}

Future<void> _openFolderMenu(WidgetTester tester, String name) async {
  await tester.tap(find.byTooltip(AppStrings.folderActionsFor(name)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Folders view: counts, breadcrumbs, back button and Unfiled', (
    tester,
  ) async {
    final FakeScreenshotRepository repo = FakeScreenshotRepository();
    final Folder work = await repo.createFolder(name: 'Work');
    final Folder receipts = await repo.createFolder(
      name: 'Receipts',
      parentId: work.id,
    );
    await repo.createFolder(name: 'Archive');
    repo.addForTest(_shot(1, folderId: work.id, filename: 'work_direct.png'));
    repo.addForTest(_shot(2, folderId: receipts.id, filename: 'nested.png'));
    repo.addForTest(_shot(3, filename: 'unfiled.png'));
    final deps = await buildTestDependencies(screenshots: repo);
    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();

    // Existing Library All screenshots view is preserved.
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    expect(find.text('3 screenshots'), findsOneWidget);
    expect(find.text('work_direct.png'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('library-view-screenshots')),
      findsOneWidget,
    );
    expect(find.text(AppStrings.libraryViewScreenshots), findsOneWidget);
    expect(find.text(AppStrings.libraryViewFolders), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('library-view-folders')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Archive'), findsOneWidget);
    expect(find.text('Work'), findsOneWidget);
    expect(find.text('Unfiled'), findsOneWidget);
    expect(find.text('1 screenshot here · 1 subfolder'), findsOneWidget);
    expect(
      find.text('Including subfolders: 2 screenshots · 1 subfolder'),
      findsOneWidget,
    );
    expect(find.text('1 unfiled screenshot'), findsOneWidget);

    // Open Work: direct screenshot only, immediate subfolder shown.
    await tester.tap(find.text('Work'));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.subfoldersSection), findsOneWidget);
    expect(find.text('Receipts'), findsOneWidget);
    expect(find.text('work_direct.png'), findsOneWidget);
    expect(find.text('nested.png'), findsNothing);
    expect(find.text(AppStrings.folderScreenshotsSection), findsOneWidget);
    expect(find.text('1 screenshot here · 1 subfolder'), findsOneWidget);
    expect(
      find.text('Including subfolders: 2 screenshots · 1 subfolder'),
      findsOneWidget,
    );

    // Android back returns to the root folder list.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.subfoldersSection), findsNothing);
    expect(find.text('Archive'), findsOneWidget);
    expect(find.text('Unfiled'), findsOneWidget);

    // Unfiled view shows only unfiled screenshots.
    await tester.tap(find.text('Unfiled'));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.unfiledScreenshotsSection), findsOneWidget);
    expect(find.text('unfiled.png'), findsOneWidget);
    expect(find.text('work_direct.png'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // Nested navigation and breadcrumb navigation.
    await tester.tap(find.text('Work'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Receipts'));
    await tester.pumpAndSettle();
    expect(find.text('nested.png'), findsOneWidget);
    expect(find.text('work_direct.png'), findsNothing);
    await tester.tap(find.widgetWithText(TextButton, AppStrings.folders));
    await tester.pumpAndSettle();
    expect(find.text('Archive'), findsOneWidget);
    expect(find.text('Work'), findsOneWidget);
  });

  testWidgets('Create, duplicate check, rename, subfolder and empty states', (
    tester,
  ) async {
    final FakeScreenshotRepository repo = FakeScreenshotRepository();
    final deps = await buildTestDependencies(screenshots: repo);
    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();
    await _openFolders(tester);
    expect(find.text(AppStrings.folderEmptyRoot), findsOneWidget);

    // Create root folder.
    await tester.tap(find.widgetWithText(AppPrimaryButton, AppStrings.newFolder));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Archive');
    await tester.tap(find.widgetWithText(FilledButton, AppStrings.create));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.folderCreated), findsOneWidget);
    expect(find.text('Archive'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Duplicate root name is rejected case-insensitively.
    await tester.tap(
      find.widgetWithText(AppSecondaryButton, AppStrings.newFolder),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  archive ');
    await tester.tap(find.widgetWithText(FilledButton, AppStrings.create));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.folderNameDuplicate), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, AppStrings.cancel));
    await tester.pumpAndSettle();

    // Rename via accessible overflow menu.
    await _openFolderMenu(tester, 'Archive');
    expect(find.text(AppStrings.newSubfolder), findsOneWidget);
    await tester.tap(find.text(AppStrings.renameFolder));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Old stuff');
    await tester.tap(find.widgetWithText(FilledButton, AppStrings.save));
    await tester.pumpAndSettle();
    expect(find.text('Old stuff'), findsOneWidget);
    expect(find.text(AppStrings.folderSaved), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Empty folder state and subfolder creation through the header button.
    await tester.tap(find.text('Old stuff'));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.folderEmpty), findsOneWidget);
    await tester.tap(
      find.widgetWithText(AppSecondaryButton, AppStrings.newSubfolder),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Child');
    await tester.tap(find.widgetWithText(FilledButton, AppStrings.create));
    await tester.pumpAndSettle();
    expect(find.text('Child'), findsOneWidget);
    expect(find.text(AppStrings.folderCreated), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Create a subfolder from the folder overflow menu.
    await _openFolderMenu(tester, 'Child');
    await tester.tap(find.text(AppStrings.newSubfolder).last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Grand');
    await tester.tap(find.widgetWithText(FilledButton, AppStrings.create));
    await tester.pumpAndSettle();
    final Folder oldStuff = (await repo.childFolders(null)).single;
    final Folder child = (await repo.childFolders(oldStuff.id)).single;
    expect((await repo.childFolders(child.id)).single.name, 'Grand');
  });

  testWidgets('Move folder detects conflicts and moves to destination', (
    tester,
  ) async {
    final FakeScreenshotRepository repo = FakeScreenshotRepository();
    final Folder work = await repo.createFolder(name: 'Work');
    await repo.createFolder(name: 'Archive');
    final Folder reports = await repo.createFolder(name: 'Reports');
    await repo.createFolder(name: 'Reports', parentId: work.id);
    final deps = await buildTestDependencies(screenshots: repo);
    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();
    await _openFolders(tester);

    await _openFolderMenu(tester, 'Reports');
    await tester.tap(find.text(AppStrings.moveFolder));
    await tester.pumpAndSettle();
    Text destinationText() => tester.widget<Text>(
      find.byKey(const ValueKey<String>('folder_picker_destination')),
    );
    expect(destinationText().data, AppStrings.topLevel);
    Finder inPicker(String text) => find.descendant(
      of: find.byType(FolderPickerSheet),
      matching: find.text(text),
    );
    await tester.tap(inPicker('Work'));
    await tester.pumpAndSettle();
    expect(destinationText().data, 'Work');
    await tester.tap(find.widgetWithText(FilledButton, AppStrings.moveHere));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.folderConflictTitle), findsOneWidget);
    expect(find.textContaining('Reports'), findsWidgets);
    await tester.tap(
      find.widgetWithText(TextButton, AppStrings.folderDeleteConflictClose),
    );
    await tester.pumpAndSettle();
    // Data unchanged after conflict.
    expect((await repo.folderPath(reports.id)).single.parentId, isNull);

    // Successful move into Archive.
    await _openFolderMenu(tester, 'Reports');
    await tester.tap(find.text(AppStrings.moveFolder));
    await tester.pumpAndSettle();
    await tester.tap(inPicker('Archive'));
    await tester.pumpAndSettle();
    expect(destinationText().data, 'Archive');
    await tester.tap(find.widgetWithText(FilledButton, AppStrings.moveHere));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.folderMoved), findsOneWidget);
    expect((await repo.folderPath(reports.id)).last.parentId, isNotNull);
    final Folder archive = (await repo.childFolders(null)).firstWhere(
      (Folder f) => f.name == 'Archive',
    );
    expect((await repo.folderPath(reports.id)).last.parentId, archive.id);
  });

  testWidgets('Delete folder confirms, preserves data and blocks conflicts', (
    tester,
  ) async {
    final FakeScreenshotRepository repo = FakeScreenshotRepository();
    final Folder temp = await repo.createFolder(name: 'Temp');
    final Folder child = await repo.createFolder(
      name: 'Child',
      parentId: temp.id,
    );
    repo.addForTest(_shot(4, folderId: temp.id, filename: 'temp_direct.png'));
    repo.addForTest(_shot(5, folderId: child.id, filename: 'nested_keep.png'));
    await repo.createFolder(name: 'Shared');
    final Folder source = await repo.createFolder(name: 'Source');
    await repo.createFolder(name: 'Shared', parentId: source.id);
    final deps = await buildTestDependencies(screenshots: repo);
    await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
    await tester.pumpAndSettle();
    await _openFolders(tester);

    await _openFolderMenu(tester, 'Temp');
    await tester.tap(find.text(AppStrings.deleteFolder));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.folderDeleteTitle), findsOneWidget);
    expect(find.textContaining('moves to Unfiled'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, AppStrings.delete));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.folderDeleted), findsOneWidget);
    expect(await repo.folderPath(temp.id), isEmpty);
    expect((await repo.getById(4))!.folderId, isNull);
    final List<Folder> roots = await repo.childFolders(null);
    expect(roots.any((Folder f) => f.id == child.id), isTrue);
    expect((await repo.getById(5))!.folderId, child.id);

    // Conflict blocks deletion before the confirmation dialog.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await _openFolderMenu(tester, 'Source');
    await tester.tap(find.text(AppStrings.deleteFolder));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.folderConflictTitle), findsOneWidget);
    expect(find.textContaining('Shared'), findsWidgets);
    await tester.tap(
      find.widgetWithText(TextButton, AppStrings.folderDeleteConflictClose),
    );
    await tester.pumpAndSettle();
    expect(await repo.folderPath(source.id), isNotEmpty);
    expect((await repo.childFolders(source.id)).single.name, 'Shared');
  });

  testWidgets('Details folder section: picker navigation, create and remove', (
    tester,
  ) async {
    final FakeScreenshotRepository repo = FakeScreenshotRepository();
    final Folder work = await repo.createFolder(name: 'Work');
    await repo.createFolder(name: 'Receipts', parentId: work.id);
    repo.addForTest(_shot(1, filename: 'unfiled.png'));
    final deps = await buildTestDependencies(screenshots: repo);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: DetailsScreen(dependencies: deps, screenshotId: 1),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(AppStrings.folder),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.folder), findsWidgets);
    expect(find.text(AppStrings.unfiled), findsOneWidget);
    expect(find.text(AppStrings.removeFromFolder), findsNothing);
    await tester.scrollUntilVisible(
      find.text(AppStrings.moveToFolder),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(AppStrings.moveToFolder));
    await tester.pumpAndSettle();
    Text destinationText() => tester.widget<Text>(
      find.byKey(const ValueKey<String>('folder_picker_destination')),
    );
    Finder inPicker(String text) => find.descendant(
      of: find.byType(FolderPickerSheet),
      matching: find.text(text),
    );
    expect(destinationText().data, AppStrings.unfiled);
    await tester.tap(inPicker('Work'));
    await tester.pumpAndSettle();
    expect(destinationText().data, 'Work');
    await tester.tap(inPicker('Receipts'));
    await tester.pumpAndSettle();
    expect(destinationText().data, 'Work > Receipts');

    // Create the destination folder inside the picker.
    await tester.tap(find.text(AppStrings.folderPickerNewFolder));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Invoices');
    await tester.tap(find.widgetWithText(FilledButton, AppStrings.create));
    await tester.pumpAndSettle();
    expect(destinationText().data, 'Work > Receipts > Invoices');
    await tester.tap(find.widgetWithText(FilledButton, AppStrings.moveHere));
    await tester.pumpAndSettle();

    final Folder invoices = (await repo.allFolders()).firstWhere(
      (Folder f) => f.name == 'Invoices',
    );
    expect((await repo.getById(1))!.folderId, invoices.id);
    expect(find.text('Work > Receipts > Invoices'), findsOneWidget);
    expect(find.text(AppStrings.folderMovedTo), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Remove screenshot from its folder.
    await tester.ensureVisible(find.text(AppStrings.removeFromFolder));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.removeFromFolder));
    await tester.pumpAndSettle();
    expect((await repo.getById(1))!.folderId, isNull);
    expect(find.text(AppStrings.folderRemoved), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(AppStrings.unfiled),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.unfiled), findsOneWidget);
  });

  testWidgets('Folders view stays usable at 2x text in Light, Dark and System', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(640, 1280);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final ThemeMode mode in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
      ThemeMode.system,
    ]) {
      final FakeScreenshotRepository repo = FakeScreenshotRepository();
      final Folder work = await repo.createFolder(name: 'Work');
      await repo.createFolder(name: 'Receipts', parentId: work.id);
      repo.addForTest(_shot(1, folderId: work.id, filename: 'work.png'));
      final deps = await buildTestDependencies(
        screenshots: repo,
        themeMode: mode,
      );
      await tester.pumpWidget(ResiboBaiApp(dependencies: deps));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('library-view-folders')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('library-view-folders')),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(
        find.byTooltip(AppStrings.folderActionsFor('Work')),
      );
      await tester.pumpAndSettle();
      final SemanticsHandle handle = tester.ensureSemantics();
      final SemanticsData menu = tester
          .getSemantics(find.byTooltip(AppStrings.folderActionsFor('Work')))
          .getSemanticsData();
      expect(menu.hasAction(SemanticsAction.tap), isTrue);
      handle.dispose();
      await tester.ensureVisible(find.text('Work'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Work'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('work.png'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }
  });
}
