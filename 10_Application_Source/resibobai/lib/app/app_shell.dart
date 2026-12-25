import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../ui/home/home_screen.dart';
import '../ui/import/import_progress_screen.dart';
import '../ui/library/library_screen.dart';
import '../ui/screenshot_details/details_screen.dart';
import '../ui/search/search_screen.dart';
import '../ui/settings/settings_screen.dart';
import 'app_dependencies.dart';
import 'home_view_model.dart';
import 'library_view_model.dart';
import 'search_view_model.dart';

/// Primary shell with Home, Library and Search tabs. Each tab keeps its own
/// state in an [IndexedStack] so scroll position and filters survive normal
/// tab navigation.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;
  late final HomeViewModel _homeViewModel;
  late final LibraryViewModel _libraryViewModel;
  late final SearchViewModel _searchViewModel;
  final ValueNotifier<int> _searchFocusRequest = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _homeViewModel = HomeViewModel(widget.dependencies.screenshots);
    _libraryViewModel = LibraryViewModel(
      repository: widget.dependencies.screenshots,
      settings: widget.dependencies.settings,
    );
    _searchViewModel = SearchViewModel(
      repository: widget.dependencies.screenshots,
      settings: widget.dependencies.settings,
      searchHistory: widget.dependencies.searchHistory,
    );
    // Recover a lost Android picker result, if any, after first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.dependencies.importController.recoverLostData();
    });
  }

  @override
  void dispose() {
    _homeViewModel.dispose();
    _libraryViewModel.dispose();
    _searchViewModel.dispose();
    _searchFocusRequest.dispose();
    super.dispose();
  }

  void _openSearch({bool focusField = false}) {
    setState(() => _index = 2);
    if (focusField) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocusRequest.value++;
      });
    }
  }

  Future<void> _openLibrary() async {
    setState(() => _index = 1);
    _libraryViewModel.showScreenshots();
    await _libraryViewModel.clearAllFilters();
  }

  Future<void> _openCategory(int categoryId) async {
    setState(() => _index = 1);
    _libraryViewModel.showScreenshots();
    await _libraryViewModel.clearAllFilters();
    await _libraryViewModel.selectCategory(categoryId);
  }

  Future<void> _openFavorites() async {
    setState(() => _index = 1);
    _libraryViewModel.showScreenshots();
    await _libraryViewModel.clearAllFilters();
    await _libraryViewModel.selectFavoritesOnly(true);
  }

  void _openImport({int? folderId}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ImportProgressScreen(
          controller: widget.dependencies.importController,
          repository: widget.dependencies.screenshots,
          folderId: folderId,
        ),
      ),
    );
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(dependencies: widget.dependencies),
      ),
    );
  }

  void _openDetails(int screenshotId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DetailsScreen(
          dependencies: widget.dependencies,
          screenshotId: screenshotId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: <Widget>[
          HomeScreen(
            viewModel: _homeViewModel,
            storage: widget.dependencies.storage,
            onOpenSettings: _openSettings,
            onOpenSearch: () => _openSearch(focusField: true),
            onImport: () => _openImport(),
            onOpenLibrary: _openLibrary,
            onOpenCategory: _openCategory,
            onOpenFavorites: _openFavorites,
            onOpenDetails: (s) => _openDetails(s.id),
          ),
          LibraryScreen(
            viewModel: _libraryViewModel,
            storage: widget.dependencies.storage,
            onImport: () => _openImport(),
            onImportInto: (int? folderId) => _openImport(folderId: folderId),
            onOpenDetails: (s) => _openDetails(s.id),
            batchActions: widget.dependencies.batchActions,
          ),
          SearchScreen(
            viewModel: _searchViewModel,
            storage: widget.dependencies.storage,
            focusRequest: _searchFocusRequest,
            onOpenDetails: (s) => _openDetails(s.id),
          ),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: brand.divider, width: 1)),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (int i) => setState(() => _index = i),
          destinations: const <NavigationDestination>[
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Home',
              tooltip: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.photo_library_outlined),
              selectedIcon: Icon(Icons.photo_library),
              label: 'Library',
              tooltip: 'Library',
            ),
            NavigationDestination(
              icon: Icon(Icons.search_outlined),
              selectedIcon: Icon(Icons.search),
              label: 'Search',
              tooltip: 'Search',
            ),
          ],
        ),
      ),
    );
  }
}
