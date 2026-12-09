import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/avatar_palette.dart';
import '../../core/utils/storage_urls.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/loading_skeleton.dart';
import '../shell/murex_top_bar.dart';
import '../../core/widgets/forward_chevron.dart';

/// The two counts on a profile are lists: this is one of them, opened by
/// tapping the number. Followers and following are the same screen with the
/// side of the relation flipped, never two near-copies.
class ConnectionsScreen extends ConsumerStatefulWidget {
  const ConnectionsScreen({
    super.key,
    required this.userId,
    required this.kind,
  });

  final String userId;
  final String kind;

  @override
  ConsumerState<ConnectionsScreen> createState() => _ConnectionsScreenState();
}

class _ConnectionsScreenState extends ConsumerState<ConnectionsScreen> {
  late Future<List<Map<String, dynamic>>> _future = _load();

  bool get _isFollowers => widget.kind != 'following';

  String _t(String ar, String en) =>
      Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

  Future<List<Map<String, dynamic>>> _load() async {
    try {
      final db = Supabase.instance.client;
      final rows = _isFollowers
          ? await db
              .from('follows')
              .select('follower_id, profiles!follows_follower_id_fkey('
                  'id, username, display_name, avatar_path, bio)')
              .eq('following_id', widget.userId)
              .limit(200)
          : await db
              .from('follows')
              .select('following_id, profiles!follows_following_id_fkey('
                  'id, username, display_name, avatar_path, bio)')
              .eq('follower_id', widget.userId)
              .limit(200);
      return (rows as List)
          .map((row) {
            final map = Map<String, dynamic>.from(row as Map);
            final person = map['profiles'];
            return person is Map
                ? Map<String, dynamic>.from(person)
                : <String, dynamic>{};
          })
          .where((person) => (person['id']?.toString() ?? '').isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? AppColors.darkTint
          : AppColors.lightTint,
      appBar: MurexTopBar(
        showBack: true,
        onBack: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/explore');
          }
        },
        title: Text(_isFollowers ? l10n.followers : l10n.t('followingCount')),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          final next = _load();
          setState(() => _future = next);
          await next;
        },
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const LoadingSkeleton();
            }
            final people = snapshot.data ?? const <Map<String, dynamic>>[];
            if (people.isEmpty) {
              return EmptyState(
                icon: Icons.people_outline_rounded,
                title: _isFollowers
                    ? _t('مفيش متابعين لسه', 'No followers yet')
                    : _t('مش متابع حد لسه', 'Not following anyone yet'),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 28),
              itemCount: people.length,
              separatorBuilder: (context, index) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final person = people[index];
                final id = person['id']?.toString() ?? '';
                final displayName =
                    (person['display_name'] as String?)?.trim() ?? '';
                final username = (person['username'] as String?)?.trim() ?? '';
                final bio = (person['bio'] as String?)?.trim() ?? '';
                final avatarUrl =
                    avatarPublicUrl(person['avatar_path'] as String?) ?? '';
                final label = displayName.isNotEmpty ? displayName : username;
                // A person is a card here, the same card the rest of the app
                // uses, not a bare row on the page tint.
                return Material(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? AppColors.darkSurface
                      : Colors.white,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: AppColors.lightTintBorder),
                  ),
                  child: ListTile(
                    onTap: id.isEmpty ? null : () => context.push('/user/$id'),
                    leading: Container(
                      width: 42,
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: avatarColorFor(id),
                        shape: BoxShape.circle,
                        image: avatarUrl.isNotEmpty
                            ? DecorationImage(
                                image: CachedNetworkImageProvider(avatarUrl),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      child: avatarUrl.isEmpty
                          ? Text(
                              avatarInitialFor(label),
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            )
                          : null,
                    ),
                    title: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1B2130),
                      ),
                    ),
                    subtitle: Text(
                      bio.isNotEmpty
                          ? bio
                          : (username.isNotEmpty ? '@$username' : ''),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF8A93A8),
                      ),
                    ),
                    trailing: const ForwardChevron(
                      size: 11,
                      color: Color(0xFFB6BFD4),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
