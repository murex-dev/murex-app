import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/data/entitlements.dart';
import '../../core/data/plan_tiers.dart';
import '../../core/theme/app_theme.dart';
import '../shell/murex_top_bar.dart';

/// The plans, priced and laid out to be chosen: monthly or yearly, three paid
/// tiers on one ladder, the recommended one marked, and a comparison table
/// under them for the detail.
///
/// No payment provider is wired, so nothing here charges. The request path
/// stays, and it says plainly that activation is by request and review.
class PlansScreen extends ConsumerStatefulWidget {
  const PlansScreen({super.key});

  @override
  ConsumerState<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends ConsumerState<PlansScreen> {
  bool _yearly = true;
  String? _requestedTier;

  static const _requestKey = 'plan.pro_requested';
  static const _requestTierKey = 'plan.requested_tier';

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _requestedTier = prefs.getString(_requestTierKey);
      });
    } catch (_) {
      // no store: the screen still works for this visit
    }
  }

  Future<void> _request(PlanSpec spec) async {
    setState(() => _requestedTier = spec.tier.name);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_requestKey, true);
      await prefs.setString(_requestTierKey, spec.tier.name);
    } catch (_) {
      // the screen already shows the answer; the store can catch up
    }
    ref.invalidate(entitlementsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130);
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478);
    final card = isDark ? const Color(0xFF171C2C) : Colors.white;
    final line = isDark ? const Color(0xFF2A3147) : AppColors.lightTintBorder;
    final ent = ref.watch(entitlementsProvider).valueOrNull;
    final active = ent?.spec;
    final activeName = active?.name ??
        (_requestedTier != null ? 'طلب مرفوع' : 'مجاني');

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkTint : AppColors.lightTint,
      appBar: MurexTopBar(
        showBack: true,
        onBack: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/profile');
          }
        },
        title: const Text('الخطة والاشتراك'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: line),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('خطتك دلوقتي',
                          style: TextStyle(fontSize: 12, color: muted)),
                      const SizedBox(height: 4),
                      Text(
                        activeName,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: ink,
                        ),
                      ),
                    ],
                  ),
                ),
                if (active != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.brandViolet.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'مفعّلة',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.brandViolet),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _BillingToggle(
            yearly: _yearly,
            onChanged: (v) => setState(() => _yearly = v),
            muted: muted,
            line: line,
            card: card,
          ),
          const SizedBox(height: 16),
          for (final spec in kPlanTiers) ...[
            _TierCard(
              spec: spec,
              yearly: _yearly,
              active: active?.tier == spec.tier,
              requested: _requestedTier == spec.tier.name,
              onRequest: () => _request(spec),
            ),
            const SizedBox(height: 14),
          ],
          const SizedBox(height: 6),
          Text('كل اللي في الجدول ده شغال في التطبيق.',
              style: TextStyle(fontSize: 11.5, color: muted)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: line),
            ),
            child: Column(
              children: [
                _CompareHead(muted: muted, ink: ink),
                const Divider(height: 1),
                _compareRow('الترتيب في النتايج', const ['عادي', 'أولوية', 'أعلى', 'الأعلى'],
                    muted: muted, ink: ink),
                _compareRow('شارة التوثيق', const ['مش متاحة', 'متاحة', 'متاحة', 'متاحة'],
                    muted: muted, ink: ink),
                _compareRow('عروض في الشهر', const ['5', '20', '50', 'بلا حد'],
                    muted: muted, ink: ink),
                _compareRow('فرص مميزة', const ['0', '3', '6', '12'],
                    muted: muted, ink: ink),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'الدفع مش موصول في النسخة دي، والتفعيل بيتم بطلب ومراجعة.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: muted),
          ),
        ],
      ),
    );
  }

  Widget _compareRow(String label, List<String> cells,
      {required Color muted, required Color ink}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Text(label,
                style: TextStyle(
                    fontSize: 11.5, fontWeight: FontWeight.w700, color: ink)),
          ),
          for (var i = 0; i < cells.length; i++)
            Expanded(
              flex: 3,
              child: Text(
                cells[i],
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: i == 0 ? FontWeight.w500 : FontWeight.w800,
                  color: i == 0 ? muted : AppColors.brandViolet,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CompareHead extends StatelessWidget {
  const _CompareHead({required this.muted, required this.ink});

  final Color muted;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    const names = ['مجاني', 'برو', 'بلس', 'أعمال'];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Text('إيه اللي بيتغير',
                style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: ink)),
          ),
          for (final n in names)
            Expanded(
              flex: 3,
              child: Text(
                n,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: n == 'مجاني' ? muted : AppColors.brandViolet),
              ),
            ),
        ],
      ),
    );
  }
}

/// Monthly or yearly, with the yearly saving on the control itself.
class _BillingToggle extends StatelessWidget {
  const _BillingToggle({
    required this.yearly,
    required this.onChanged,
    required this.muted,
    required this.line,
    required this.card,
  });

  final bool yearly;
  final ValueChanged<bool> onChanged;
  final Color muted;
  final Color line;
  final Color card;

  @override
  Widget build(BuildContext context) {
    Widget option(String label, bool value) {
      final selected = yearly == value;
      return Expanded(
        child: GestureDetector(
          onTap: () => onChanged(value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              color: selected ? AppColors.brandViolet : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : muted,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: line),
      ),
      child: Column(
        children: [
          Row(children: [option('شهري', false), option('سنوي', true)]),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.brandViolet.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'السنوي بيوفّر شهرين على كل خطة',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.brandViolet,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TierCard extends StatelessWidget {
  const _TierCard({
    required this.spec,
    required this.yearly,
    required this.active,
    required this.requested,
    required this.onRequest,
  });

  final PlanSpec spec;
  final bool yearly;
  final bool active;
  final bool requested;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130);
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478);
    final card = isDark ? const Color(0xFF171C2C) : Colors.white;
    final line = isDark ? const Color(0xFF2A3147) : AppColors.lightTintBorder;
    final accent = spec.recommended ? AppColors.brandViolet : line;
    final price = yearly ? spec.yearly : spec.monthly;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent, width: spec.recommended ? 1.6 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(spec.name,
                  style: TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w900, color: ink)),
              const SizedBox(width: 8),
              if (spec.recommended)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.brandViolet,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text('الأكثر اختيارًا',
                      style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Colors.white)),
                ),
              const Spacer(),
              if (active)
                const Icon(Icons.check_circle_rounded,
                    size: 18, color: AppColors.lightSuccess),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('$price',
                  style: TextStyle(
                      fontSize: 26,
                      height: 1,
                      fontWeight: FontWeight.w900,
                      color: ink)),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(yearly ? 'ج.م / سنة' : 'ج.م / شهر',
                    style: TextStyle(fontSize: 12, color: muted)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (yearly)
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('≈ ${spec.perMonthOnYearly} ج.م في الشهر',
                    style: TextStyle(fontSize: 11.5, color: muted)),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.lightSuccess.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'وفّر شهرين',
                    style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.lightSuccess),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 12),
          for (final feature in spec.features)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                children: [
                  const Icon(Icons.check_rounded,
                      size: 15, color: AppColors.brandViolet),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(feature,
                        style: TextStyle(fontSize: 12.5, color: ink)),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          if (active)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.lightSuccess.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text('خطتك الحالية',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.lightSuccess)),
            )
          else if (requested)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.lightTint,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text('طلبك مرفوع ومستني المراجعة',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w700, color: muted)),
            )
          else
            SizedBox(
              height: 46,
              child: FilledButton(
                onPressed: onRequest,
                style: FilledButton.styleFrom(
                  backgroundColor: spec.recommended
                      ? AppColors.brandViolet
                      : AppColors.lightAccent,
                  shape: const StadiumBorder(),
                ),
                child: Text('اطلب ${spec.name}',
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w800)),
              ),
            ),
        ],
      ),
    );
  }
}
