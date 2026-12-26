import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../core/widgets/app_widgets.dart';
import '../core/widgets/resibobai_wordmark.dart';

class _OnboardingPage {
  const _OnboardingPage({
    required this.title,
    required this.body,
    required this.icon,
  });

  final String title;
  final String body;
  final IconData icon;
}

const List<_OnboardingPage> _pages = <_OnboardingPage>[
  _OnboardingPage(
    title: AppStrings.onboarding1Title,
    body: AppStrings.onboarding1Body,
    icon: Icons.filter_none_rounded,
  ),
  _OnboardingPage(
    title: AppStrings.onboarding2Title,
    body: AppStrings.onboarding2Body,
    icon: Icons.document_scanner_outlined,
  ),
  _OnboardingPage(
    title: AppStrings.onboarding3Title,
    body: AppStrings.onboarding3Body,
    icon: Icons.phonelink_lock_outlined,
  ),
];

/// Three skippable first-launch onboarding pages. Completing or skipping
/// persists onboarding completion through the settings controller.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onCompleted});

  final Future<void> Function() onCompleted;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _index = 0;
  bool _finishing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    await widget.onCompleted();
    if (mounted) {
      setState(() => _finishing = false);
    }
  }

  void _next() {
    if (_index == _pages.length - 1) {
      _finish();
      return;
    }
    _controller.nextPage(
      duration: AppMotion.standard,
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isLast = _index == _pages.length - 1;
    final AppBrandColors brand = AppBrandColors.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  const Expanded(child: ResiboBaiWordmark(showTagline: true)),
                  const SizedBox(width: AppSpacing.sm),
                  TextButton(
                    onPressed: _finishing ? null : _finish,
                    child: const Text(AppStrings.skip),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (int i) => setState(() => _index = i),
                itemBuilder: (context, i) => _PageBody(page: _pages[i]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xxl,
                AppSpacing.lg,
                AppSpacing.xxl,
                AppSpacing.xxl,
              ),
              child: Column(
                children: [
                  Semantics(
                    label: 'Page ${_index + 1} of ${_pages.length}',
                    child: ExcludeSemantics(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List<Widget>.generate(_pages.length, (int i) {
                          final bool active = i == _index;
                          return AnimatedContainer(
                            duration: AppMotion.resolve(
                              context,
                              AppMotion.fast,
                            ),
                            curve: Curves.easeOut,
                            margin: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xs,
                            ),
                            width: active ? 24 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: active
                                  ? Theme.of(context).colorScheme.primary
                                  : brand.divider,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  SizedBox(
                    width: double.infinity,
                    child: AppPrimaryButton(
                      label: isLast ? AppStrings.getStarted : AppStrings.next,
                      busy: _finishing,
                      onPressed: _next,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PageBody extends StatelessWidget {
  const _PageBody({required this.page});

  final _OnboardingPage page;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xxl,
        vertical: AppSpacing.lg,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                width: 168,
                height: 168,
                decoration: BoxDecoration(
                  color: brand.intelligenceContainer,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                alignment: Alignment.center,
                child: Icon(
                  page.icon,
                  size: 68,
                  color: brand.onIntelligenceContainer,
                ),
              ),
              Positioned(
                right: -8,
                bottom: -8,
                child: Image.asset(
                  'assets/brand/smart-scan-primary.png',
                  width: 56,
                  height: 56,
                  semanticLabel: '${AppStrings.appName} logo',
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxxl),
          Text(
            page.title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.displayLarge,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            page.body,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: brand.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
