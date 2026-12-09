import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/routing/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_logo.dart';
import '../../shared/widgets/gradient_button.dart';

/// Onboarding (spec §8): three pages, shown once.
///
/// Each page carries one of the three things this app actually does, and shows
/// it as the thing itself: a portfolio, an opportunity with a budget, the
/// conversation that follows an accepted offer. No page explains the app in the
/// abstract, and none of them says welcome. Skip stays on every page, because
/// someone who already knows the app should be able to leave on the first one.
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const _OnboardingBody();
  }
}

class _OnboardingBody extends ConsumerStatefulWidget {
  const _OnboardingBody();

  @override
  ConsumerState<_OnboardingBody> createState() => _OnboardingBodyState();
}

class _OnboardingBodyState extends ConsumerState<_OnboardingBody> {
  final _pageController = PageController();
  int _page = 0;
  bool _finishing = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    await ref.read(routerNotifierProvider).markOnboardingDone();
    if (!mounted) return;
    context.go('/home');
  }

  void _next() {
    if (_page < 2) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isLast = _page == 2;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130);
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478);

    final pages = <({String title, String desc, Widget preview})>[
      (
        title: l10n.t('onboardingTitle1'),
        desc: l10n.t('onboardingDesc1'),
        preview: const _PortfolioPreview(),
      ),
      (
        title: l10n.t('onboardingTitle2'),
        desc: l10n.t('onboardingDesc2'),
        preview: const _OpportunityPreview(),
      ),
      (
        title: l10n.t('onboardingTitle3'),
        desc: l10n.t('onboardingDesc3'),
        preview: const _ConversationPreview(),
      ),
    ];

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkTint : AppColors.lightTint,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(18, 8, 8, 0),
              child: Row(
                children: [
                  const AppLogo(size: 30),
                  const Spacer(),
                  TextButton(
                    onPressed: _finish,
                    child: Text(l10n.skip),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: pages.length,
                onPageChanged: (index) => setState(() => _page = index),
                itemBuilder: (context, index) {
                  final page = pages[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 26),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(child: page.preview),
                        const SizedBox(height: 34),
                        Text(
                          page.title,
                          style: TextStyle(
                            fontSize: 23,
                            height: 1.25,
                            fontWeight: FontWeight.w900,
                            color: ink,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          page.desc,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.65,
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(pages.length, (index) {
                final selected = index == _page;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: selected ? 24 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.brandViolet
                        : const Color(0xFFD9DFF0),
                    borderRadius: BorderRadius.circular(4),
                  ),
                );
              }),
            ),
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: GradientButton(
                pill: true,
                onPressed: _next,
                child: Text(isLast ? l10n.getStarted : l10n.continueLabel),
              ),
            ),
            const SizedBox(height: 22),
          ],
        ),
      ),
    );
  }
}

/// The card behind every preview: the app's own surface, radius and hairline,
/// so onboarding looks like the screens it introduces.
class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.child, this.height = 300});

  final Widget child;
  final double height;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 306,
      height: height,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF171C2C) : Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: isDark ? const Color(0xFF2A3147) : const Color(0xFFE9EDFB),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1B2130).withValues(alpha: isDark ? 0.3 : 0.06),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _PortfolioPreview extends StatelessWidget {
  const _PortfolioPreview();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130);
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF8A93A8);

    Widget tile(IconData icon, List<Color> colors) => Container(
          width: 74,
          height: 74,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: colors),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Icon(icon, color: Colors.white, size: 32),
        );

    return _PreviewCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              tile(Icons.phone_android_rounded,
                  const [Color(0xFF6C4CF1), Color(0xFF9B7BFF)]),
              const SizedBox(width: 8),
              tile(Icons.dashboard_customize_outlined,
                  const [Color(0xFF2F80ED), Color(0xFF5FA8FF)]),
              const SizedBox(width: 8),
              tile(Icons.palette_outlined,
                  const [Color(0xFFF2994A), Color(0xFFFFC46B)]),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            l10n.t('obPortfolioTitle'),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: ink,
            ),
          ),
          const SizedBox(height: 4),
          const SizedBox(height: 2),
          Text(
            l10n.t('obPortfolioLine'),
            style: TextStyle(fontSize: 12, color: muted),
          ),
          const SizedBox(height: 10),
          Text(
            l10n.t('obPortfolioLine2'),
            style: TextStyle(fontSize: 12, color: muted),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFF0E9F6E).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              l10n.t('obAvailable'),
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0E9F6E),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OpportunityPreview extends StatelessWidget {
  const _OpportunityPreview();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130);
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF8A93A8);

    Widget chip(String text) => Container(
          margin: const EdgeInsetsDirectional.only(end: 6),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFF1EEFE),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF5A3FD6),
            ),
          ),
        );

    return _PreviewCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.t('obJobTitle'),
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                    color: ink,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF6C4CF1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  l10n.t('obJobNew'),
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            children: [
              chip(l10n.t('obJobBudget')),
              chip(l10n.t('obJobDays')),
              chip(l10n.t('obJobRemote')),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            l10n.t('obJobLine'),
            style: TextStyle(fontSize: 11.5, height: 1.5, color: muted),
          ),
          const SizedBox(height: 12),
          Wrap(
            children: [
              for (final skill in const ['Flutter', 'Firebase', 'REST'])
                Container(
                  margin: const EdgeInsetsDirectional.only(end: 6, bottom: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF222941)
                        : const Color(0xFFF4F6FB),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    skill,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: muted,
                    ),
                  ),
                ),
            ],
          ),
          const Spacer(),
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: const BoxDecoration(
                  color: Color(0xFFEDE8FE),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.storefront_outlined,
                    size: 14, color: Color(0xFF5A3FD6)),
              ),
              const SizedBox(width: 8),
              Text(
                l10n.t('obJobClient'),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF6C4CF1), Color(0xFF9B7BFF)],
              ),
              borderRadius: BorderRadius.circular(19),
            ),
            child: Text(
              l10n.t('obSendOffer'),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConversationPreview extends StatelessWidget {
  const _ConversationPreview();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF8A93A8);

    Widget bubble(String text, {required bool mine}) => Align(
          alignment: mine
              ? AlignmentDirectional.centerEnd
              : AlignmentDirectional.centerStart,
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: mine
                  ? const Color(0xFF6C4CF1)
                  : (isDark
                      ? const Color(0xFF222941)
                      : const Color(0xFFF1F3FA)),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: mine ? Colors.white : (isDark ? Colors.white : const Color(0xFF1B2130)),
              ),
            ),
          ),
        );

    return _PreviewCard(
      height: 280,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          bubble(l10n.t('obAccepted'), mine: false),
          bubble(l10n.t('obStartWhen'), mine: true),
          bubble(l10n.t('obReply'), mine: false),
          const Spacer(),
          Container(
            height: 38,
            padding: const EdgeInsetsDirectional.only(start: 14, end: 6),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF222941) : const Color(0xFFF4F6FB),
              borderRadius: BorderRadius.circular(19),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.t('obTypeMessage'),
                    style: TextStyle(fontSize: 11.5, color: muted),
                  ),
                ),
                // a send arrow must point the way it is sent, in either
                // direction the app is read
                const Directionality(
                  textDirection: TextDirection.ltr,
                  child: const Icon(Icons.send_rounded,
                      size: 18, color: Color(0xFF6C4CF1)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
