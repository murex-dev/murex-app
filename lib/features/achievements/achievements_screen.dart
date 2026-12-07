import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/supabase_client.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/loading_skeleton.dart';

/// Bilingual copy that does not live in the shared localizations file yet.
String _t(BuildContext context, String ar, String en) =>
    AppLocalizations.of(context).isArabic ? ar : en;

/// Achievements (spec §21): badges earned from real activity.
///
/// `achievements` holds the definitions, `user_achievements` holds what the
/// server has awarded. The app only reads here: there is no insert path for a
/// client, because a badge the user grants themselves is worth nothing.
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _Badge {
  const _Badge({
    required this.id,
    required this.code,
    required this.title,
    required this.description,
    required this.awardedAt,
  });

  final String id;
  final String code;
  final String title;
  final String description;
  final DateTime? awardedAt;

  bool get isEarned => awardedAt != null;
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  Future<List<_Badge>>? _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<List<_Badge>> _load() async {
    final userId = AuthService().currentUser?.id;
    final definitionRows = await SupabaseService.client
        .from('achievements')
        .select()
        .order('created_at', ascending: true);

    final awarded = <String, DateTime?>{};
    if (userId != null) {
      final awardedRows = await SupabaseService.client
          .from('user_achievements')
          .select()
          .eq('user_id', userId);
      for (final row in (awardedRows as List)) {
        final map = Map<String, dynamic>.from(row as Map);
        awarded[map['achievement_id'].toString()] =
            DateTime.tryParse('${map['awarded_at']}');
      }
    }

    final badges = (definitionRows as List).map((row) {
      final map = Map<String, dynamic>.from(row as Map);
      final id = map['id'].toString();
      return _Badge(
        id: id,
        code: (map['code'] ?? '').toString(),
        title: (map['title'] ?? '').toString(),
        description: (map['description'] ?? '').toString(),
        awardedAt: awarded[id],
      );
    }).toList();

    // Earned first, then the locked ones in their original order.
    badges.sort((a, b) {
      if (a.isEarned == b.isEarned) return 0;
      return a.isEarned ? -1 : 1;
    });
    return badges;
  }

  void _openBadge(_Badge badge) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    badge.isEarned
                        ? Icons.military_tech
                        : Icons.lock_outline,
                    color: badge.isEarned
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(badge.title, style: theme.textTheme.titleLarge),
                  ),
                ],
              ),
              if (badge.description.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(badge.description),
              ],
              const SizedBox(height: 12),
              Text(
                badge.isEarned
                    ? _t(context, 'تم الحصول عليه', 'Earned')
                    : _t(
                        context,
                        'لم تحصل عليه بعد',
                        'Not earned yet',
                      ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.achievements)),
      body: FutureBuilder<List<_Badge>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingSkeleton();
          }
          if (snapshot.hasError) {
            return EmptyState(
              icon: Icons.cloud_off_outlined,
              title: _t(context, 'تعذر تحميل الإنجازات', 'Could not load achievements'),
              subtitle: l10n.retry,
            );
          }
          final badges = snapshot.data ?? const <_Badge>[];
          if (badges.isEmpty) {
            return EmptyState(
              icon: Icons.military_tech_outlined,
              title: _t(context, 'لا توجد شارات بعد', 'No badges yet'),
              subtitle: _t(
                context,
                'الشارات تُعرَّف من فريق MuRex وتُمنح من الخادم عند تحقق شروطها.',
                'Badges are defined by the MuRex team and awarded by the server when their conditions are met.',
              ),
            );
          }

          final earned = badges.where((badge) => badge.isEarned).length;

          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _t(
                            context,
                            '$earned من ${badges.length} شارة',
                            '$earned of ${badges.length} badges',
                          ),
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: badges.isEmpty ? 0 : earned / badges.length,
                            minHeight: 8,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.05,
                  ),
                  itemCount: badges.length,
                  itemBuilder: (context, index) {
                    final badge = badges[index];
                    return _BadgeTile(
                      badge: badge,
                      onTap: () => _openBadge(badge),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.badge, required this.onTap});

  final _Badge badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final earned = badge.isEarned;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: earned
              ? theme.colorScheme.primaryContainer
              : theme.colorScheme.surfaceContainerHighest,
          border: Border.all(
            color: earned
                ? theme.colorScheme.primary
                : theme.colorScheme.outlineVariant,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              earned ? Icons.military_tech : Icons.lock_outline,
              size: 34,
              color: earned
                  ? theme.colorScheme.onPrimaryContainer
                  : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            Text(
              badge.title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge?.copyWith(
                color: earned
                    ? theme.colorScheme.onPrimaryContainer
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
