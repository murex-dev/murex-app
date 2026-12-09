import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/routing/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_logo.dart';
import '../../shared/widgets/feature_page.dart';
import '../../shared/widgets/gradient_button.dart';
import '../../shared/widgets/job_card.dart';
import '../../shared/widgets/message_bubble.dart';
import '../../shared/widgets/project_card.dart';

/// Onboarding (spec §8): three pages, shown once.
///
/// Each page carries one of the three things this app actually does, and shows
/// it with the same widgets the app uses after sign-up: the real project card
/// from the portfolio grid, the real job card from the jobs list, the real chat
/// bubble. A preview built from lookalikes would promise a design the person
/// never meets again, so the previews are the components themselves with
/// sample data.
///
/// Skip stays on every page, because someone who already knows the app should
/// be able to leave on the first one.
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

  /// Sample rows for the previews. They are shaped exactly like the rows the
  /// screens read, so the same widgets render them.
  static const Map<String, dynamic> _projectOne = {
    'name': 'تطبيق توصيل',
    'status': 'completed',
    'technologies': ['Flutter', 'Firebase'],
  };
  static const Map<String, dynamic> _projectTwo = {
    'name': 'متجر ملابس',
    'status': 'in_progress',
    'technologies': ['Next.js', 'Stripe'],
  };
  static const Map<String, dynamic> _job = {
    'title': 'مطلوب مبرمج فلاتر',
    'description': 'تطبيق طلبات صغير، الديزاين جاهز، والكود يبدأ من الصفر.',
    'budget': 5000,
    'duration': 5,
    'specialty': 'mobile',
    'profiles': {'display_name': 'شركة ناشئة', 'city': 'القاهرة'},
  };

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
        preview: const _PortfolioPreview(
          projectOne: _projectOne,
          projectTwo: _projectTwo,
        ),
      ),
      (
        title: l10n.t('onboardingTitle2'),
        desc: l10n.t('onboardingDesc2'),
        preview: const _OpportunityPreview(job: _job),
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
                key: const ValueKey('obNext'),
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

/// The portfolio as the profile draws it: two columns of the same project
/// card, and the availability chip under them.
class _PortfolioPreview extends StatelessWidget {
  const _PortfolioPreview({required this.projectOne, required this.projectTwo});

  final Map<String, dynamic> projectOne;
  final Map<String, dynamic> projectTwo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        // two real cards side by side: measure the space given instead of
        // assuming a phone width
        final width = constraints.maxWidth.isFinite
            ? (constraints.maxWidth < 310 ? constraints.maxWidth : 310.0)
            : 310.0;
        final cardWidth = (width - 10) / 2;
        final cardHeight = cardWidth / 0.86 + (scale - 1) * 52;
        return SizedBox(
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: cardWidth,
                    height: cardHeight,
                    child: ProjectCard(project: projectOne),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: cardWidth,
                    height: cardHeight,
                    child: ProjectCard(project: projectTwo),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ChipPill(
                label: l10n.t('obAvailable'),
                icon: Icons.work_outline_rounded,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The jobs list as it is: the real card, with the action the person takes on
/// it under the same button the app uses everywhere.
class _OpportunityPreview extends StatelessWidget {
  const _OpportunityPreview({required this.job});

  final Map<String, dynamic> job;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      width: 310,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          JobCard(job: job),
          const SizedBox(height: 12),
          IgnorePointer(
            child: GradientButton(
              pill: true,
              height: 44,
              onPressed: () {},
              child: Text(l10n.t('obSendOffer')),
            ),
          ),
        ],
      ),
    );
  }
}

/// The conversation after an offer is accepted, in the app's own bubbles.
class _ConversationPreview extends StatelessWidget {
  const _ConversationPreview();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF8A93A8);

    return SizedBox(
      width: 310,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MessageBubble(
            body: l10n.t('obAccepted'),
            time: '10:24',
            isMine: false,
          ),
          MessageBubble(
            body: l10n.t('obStartWhen'),
            time: '10:25',
            isMine: true,
          ),
          MessageBubble(
            body: l10n.t('obReply'),
            time: '10:26',
            isMine: false,
          ),
          const SizedBox(height: 6),
          Container(
            height: 44,
            padding: const EdgeInsetsDirectional.only(start: 14, end: 6),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF222941) : Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color:
                    isDark ? const Color(0xFF2A3147) : const Color(0xFFE9EDFB),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.t('obTypeMessage'),
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                ),
                const Directionality(
                  textDirection: TextDirection.ltr,
                  child: Icon(Icons.send_rounded,
                      size: 18, color: AppColors.lightAccent),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
