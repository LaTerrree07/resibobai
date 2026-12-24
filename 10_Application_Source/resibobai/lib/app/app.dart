import 'package:flutter/material.dart';

import '../core/constants/app_strings.dart';
import '../core/theme/app_theme.dart';
import '../ui/onboarding/onboarding_screen.dart';
import 'app_dependencies.dart';
import 'app_shell.dart';

/// Root application widget. Listens to [SettingsController] for theme mode
/// and onboarding state.
class ResiboBaiApp extends StatelessWidget {
  const ResiboBaiApp({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: dependencies.settings,
      builder: (context, _) {
        return MaterialApp(
          title: AppStrings.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: dependencies.settings.themeMode,
          home: _Root(dependencies: dependencies),
        );
      },
    );
  }
}

class _Root extends StatelessWidget {
  const _Root({required this.dependencies});

  final AppDependencies dependencies;

  @override
  Widget build(BuildContext context) {
    final settings = dependencies.settings;
    if (!settings.onboardingCompleted) {
      return OnboardingScreen(onCompleted: settings.completeOnboarding);
    }
    return AppShell(dependencies: dependencies);
  }
}
