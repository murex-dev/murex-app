import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/data/active_role.dart';
import '../../core/routing/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../shell/murex_top_bar.dart';
import '../../core/widgets/forward_chevron.dart';

/// The question the whole app hangs on, asked once, before anything else.
/// There is no skip: an account that never chose a role gets the wrong
/// vocabulary on every screen it opens.
class ChooseRoleScreen extends ConsumerStatefulWidget {
  const ChooseRoleScreen({super.key});

  @override
  ConsumerState<ChooseRoleScreen> createState() => _ChooseRoleScreenState();
}

class _ChooseRoleScreenState extends ConsumerState<ChooseRoleScreen> {
  bool _saving = false;

  Future<void> _choose(ActiveRole role) async {
    if (_saving) return;
    setState(() => _saving = true);
    await ref.read(activeRoleProvider.notifier).set(role);
    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user != null) {
        await client.from('profiles').update({
          'account_type': role == ActiveRole.client ? 'business' : 'skill',
        }).eq('id', user.id);
      }
    } catch (_) {
      // no backend, or the row is not writable yet: the choice still holds
      // for this device, and the profile editor can set it again
    }
    await ref.read(routerNotifierProvider).markRoleChosen();
    if (!mounted) return;
    context.go(role == ActiveRole.client ? '/client' : '/provider');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130);
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478);
    return Scaffold(
      backgroundColor: isDark ? AppColors.darkTint : AppColors.lightTint,
      appBar: const MurexTopBar(title: Text('قبل ما نبدأ')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
        children: [
          // the header sits a touch inside the cards, and the title is sized to
          // leave room for the question mark at a large text scale
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'إنت هنا عشان إيه؟',
                  style: TextStyle(
                      fontSize: 22,
                      height: 1.4,
                      fontWeight: FontWeight.w900,
                      color: ink),
                ),
                const SizedBox(height: 8),
                Text(
                  'اختار دورك، والتطبيق هيعرض لك الشغل اللي يخصك. الدور بيتحدد مرة واحدة، ومش بيتغير من التطبيق بعد كده.',
                  style: TextStyle(fontSize: 13, height: 1.7, color: muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _RoleCard(
            title: 'بتشتغل',
            subtitle: 'مبرمج، مصمم، أو صاحب مهارة',
            body:
                'هتشوف الفرص المنشورة، تبعت عروضك، وتتابع شغلك وتقييمك في مكان واحد.',
            icon: Icons.handyman_rounded,
            accent: AppColors.brandViolet,
            onTap: () => _choose(ActiveRole.provider),
          ),
          const SizedBox(height: 14),
          _RoleCard(
            title: 'بتشغّل',
            subtitle: 'صاحب مشروع أو شركة',
            body:
                'هتنشر فرصتك، تشوف المهارات المرشحة لك، وتختار مين يشتغل معاك.',
            icon: Icons.business_center_rounded,
            accent: AppColors.lightAccent,
            onTap: () => _choose(ActiveRole.client),
          ),
          const SizedBox(height: 18),
          Text(
            'لو الدور غلط، كلّم الدعم. التطبيق مش بيغيّره.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: muted),
          ),
        ],
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.title,
    required this.subtitle,
    required this.body,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String body;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130);
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478);
    return Material(
      color: isDark ? const Color(0xFF171C2C) : Colors.white,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
                color: isDark ? const Color(0xFF2A3147) : AppColors.lightTintBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, size: 22, color: accent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: ink)),
                        const SizedBox(height: 2),
                        Text(subtitle,
                            style: TextStyle(fontSize: 11.5, color: muted)),
                      ],
                    ),
                  ),
                  // the card opens forward, and forward in Arabic is left
                  ForwardChevron(color: accent),
                ],
              ),
              const SizedBox(height: 12),
              Text(body,
                  style: TextStyle(fontSize: 12.5, height: 1.7, color: muted)),
            ],
          ),
        ),
      ),
    );
  }
}
