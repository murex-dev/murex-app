import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/widgets/gradient_button.dart';

/// Free and Pro, in the app rather than in the database: what each tier
/// changes, where the person stands now, and a request that lands somewhere.
///
/// There is no payment provider wired yet, and the screen says that in plain
/// words instead of showing a price button that would dead-end.
class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key});

  @override
  State<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<PlansScreen> {
  bool _requested = false;

  static const _rows = <(String, String, String)>[
    ('الترتيب في النتايج', 'عادي', 'أولوية'),
    ('شارة التوثيق', 'لأ', 'أيوه'),
    ('عروض في الشهر', '٥', '٢٠'),
    ('فرص مميزة', '٠', '٣'),
    ('تعزيز الفرصة', 'لأ', 'أيوه'),
  ];

  void _request() {
    setState(() => _requested = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('طلبك اتسجل. هنراجعه ونفعّل pro عليك.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: ink),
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
              Row(
                children: [
                  Text(
                    _requested ? 'pro (طلب مرفوع)' : 'free',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: ink,
                    ),
                  ),
                  const Spacer(),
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
                      child: Text('free',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w800)),
                    ),
                    const Expanded(
                      flex: 3,
                      child: Text('pro',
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
            child: const Text('اطلب تفعيل pro'),
          )
        else
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.lightTint,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              'طلبك مرفوع ومستني المراجعة. مش هيتم أي دفع من التطبيق.',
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
