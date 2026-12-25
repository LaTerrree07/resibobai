import 'package:flutter/material.dart';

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
    super.dispose();
  }

  void _openSearch() => setState(() => _index = 2);

  void _openLibrary() => setState(() => _index = 1);

  Future<void> _openCategory(int categoryId) async {
    setState(() => _index = 1);
    await _libraryViewModel.selectCategory(categoryId);
  }

  void _openImport() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ImportProgressScreen(
          controller: widget.dependencies.importController,
          repository: widget.dependencies.screenshots,
        ),
      ),
    );
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(settings: widget.dependencies.settings),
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
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: <Widget>[
          HomeScreen(
            viewModel: _homeViewModel,
            storage: widget.dependencies.storage,
            onOpenSettings: _openSettings,
            onOpenSearch: _openSearch,
            onImport: _openImport,
            onOpenLibrary: _openLibrary,
            onOpenCategory: _openCategory,
            onOpenDetails: (s) => _openDetails(s.id),
          ),
          LibraryScreen(
            viewModel: _libraryViewModel,
            storage: widget.dependencies.storage,
            onImport: _openImport,
            onOpenDetails: (s) => _openDetails(s.id),
          ),
          SearchScreen(
            viewModel: _searchViewModel,
            storage: widget.dependencies.storage,
            onOpenDetails: (s) => _openDetails(s.id),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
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
    );
  }
}
