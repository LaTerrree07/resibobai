import 'package:flutter/material.dart';

import '../ui/home/home_screen.dart';
import '../ui/import/import_progress_screen.dart';
import '../ui/library/library_screen.dart';
import '../ui/search/search_screen.dart';
import '../ui/settings/settings_screen.dart';
import 'app_dependencies.dart';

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

  @override
  void initState() {
    super.initState();
    // Recover a lost Android picker result, if any, after first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.dependencies.importController.recoverLostData();
    });
  }

  void _openSearch() => setState(() => _index = 2);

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: <Widget>[
          HomeScreen(
            onOpenSettings: _openSettings,
            onOpenSearch: _openSearch,
            onImport: _openImport,
          ),
          LibraryScreen(onImport: _openImport),
          const SearchScreen(),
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
