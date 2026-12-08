import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/auth_service.dart';
import '../../core/services/supabase_client.dart';
import '../../core/theme/app_theme.dart';

/// The current streak, read once and shared by the top bar.
///
/// The number is the product's promise, so it lives where a person can see it
/// from any of the main sections, not only inside the streak card on home.
final currentStreakProvider = FutureProvider.autoDispose<int>((ref) async {
  final me = AuthService().currentUser?.id;
  if (me == null) return 0;
  try {
    final row = await SupabaseService.client
        .from('streaks')
        .select('current_streak')
        .eq('user_id', me)
        .maybeSingle();
    return (row?['current_streak'] as num?)?.toInt() ?? 0;
  } catch (_) {
    // a database without the table yet shows a dot, not an error, in a bar
    return 0;
  }
});

/// The streak as it appears in the top bar: the same pill home uses.
class StreakChip extends ConsumerWidget {
  const StreakChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(currentStreakProvider);
    final loading = async.isLoading;
    final count = async.valueOrNull ?? 0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => context.push('/streak'),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            gradient: AppColors.brandGradient,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.local_fire_department_rounded,
                  size: 14, color: Colors.white),
              const SizedBox(width: 3),
              Text(
                loading ? '·' : '$count',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
