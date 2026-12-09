import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/data/entitlements.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/gradient_button.dart';

/// Free and Pro, in the app rather than in the database: what each tier
/// changes, where the person stands now, and a request that lands somewhere.
///
/// There is no payment provider wired yet, and the screen says that in plain
/// words instead of showing a price button that would dead-end.
class PlansScreen extends ConsumerStatefulWidget {
  const PlansScreen({super.key});

  @override
  ConsumerState<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends ConsumerState<PlansScreen> {
  bool _requested = false;

  static const _requestKey = 'plan.pro_requested';

  @override
  void initState() {
    super.initState();
    _restore();
  }

  /// A request forgotten the moment the screen closes is a toast, not a
  /// state. The screen opens on the answer it already gave.
  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() => _requested = prefs.getBool(_requestKey) ?? false);
    } catch (_) {
      // no store: the screen still works for this visit
    }
  }

  /// Every cell says something a person would say out loud: no yes/no pair
  /// and no bare glyphs, so each row answers "what changes for me" in words.
  static const _rows = <(String, String, String)>[
    ('الترتيب في النتايج', 'عادي', 'أولوية'),
    ('شارة التوثيق', 'مش متاحة', 'متاحة'),
    ('عروض في الشهر', '5', '20'),
    ('فرص مميزة', '0', '3'),
  ];

  Future<void> _request() async {
    setState(() => _requested = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_requestKey, true);
    } catch (_) {
      // the screen already shows the answer; the store can catch up
    }
    ref.invalidate(entitlementsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final ent = ref.watch(entitlementsProvider).valueOrNull;
    final isPro = ent?.isPro ?? false;
    final pending = isPro ? false : ((ent?.requested ?? false) || _requested);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130);
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478);
    final card = isDark ? const Color(0xFF171C2C) : Colors.white;
    final line = isDark ? const Color(0xFF2A3147) : AppColors.lightTintBorder;

    Widget row((String, String, String) r) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Expanded(
                flex: 4,
                child: Text(
                  r.$1,
                  style: TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w700, color: ink),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  r.$2,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  r.$3,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.brandViolet,
                  ),
                ),
              ),
            ],
          ),
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('خطتك دلوقتي', style: TextStyle(fontSize: 12, color: muted)),
              const SizedBox(height: 4),
              // a Wrap, not a Row: at a large text size the pill would be
              // pushed off the edge of a 320-wide phone
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 6,
                children: [
                  Text(
                    isPro ? 'برو مفعّل' : (pending ? 'برو (طلب مرفوع)' : 'مجاني'),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: ink,
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.lightTint,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'مفيش دفع في النسخة دي',
                      style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF5B6478)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: line),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 2),
                child: Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: Text('إيه اللي بيتغير',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: muted)),
                    ),
                    const Expanded(
                      flex: 3,
                      child: Text('مجاني',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w800)),
                    ),
                    const Expanded(
                      flex: 3,
                      child: Text('برو',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: AppColors.brandViolet)),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              for (final r in _rows) row(r),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (!_requested)
          GradientButton(
            pill: true,
            onPressed: _request,
            child: const Text('اطلب تفعيل برو'),
          )
        else
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.lightTint,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              'طلبك مرفوع ومستني المراجعة، وهيفضل مسجل هنا. مفيش دفع بيتم من التطبيق.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: muted),
            ),
          ),
        const SizedBox(height: 10),
        Text(
          'الدفع مش موصول في النسخة دي، والتفعيل بيتم بطلب ومراجعة.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: muted),
        ),
      ],
    );
  }
}
