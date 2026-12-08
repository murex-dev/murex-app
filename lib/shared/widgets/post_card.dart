import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/avatar_palette.dart';
import '../../core/utils/storage_urls.dart';

/// A single feed post. Parses defensively: any missing field falls back to an
/// empty string or no image instead of crashing.
///
/// The header is a stacked identity block (name, handle, relative time) with
/// the overflow menu alone on the trailing edge; the counts live in the action
/// row only, once; the row itself is three equal targets on one baseline so the
/// card answers a tap instead of sitting there as a picture.
class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    this.onTap,
    this.onLike,
    this.onComment,
    this.onShare,
    this.isLiked = false,
    this.likeCount = 0,
    this.commentCount = 0,
    this.likedBy = const [],
    this.showFollow = false,
    this.isFollowing = false,
    this.onFollow,
    this.onMore,
    this.onAuthorTap,
    this.isOwnPost = false,
  });

  final Map<String, dynamic> post;
  final VoidCallback? onTap;
  final VoidCallback? onLike;
  final VoidCallback? onComment;
  final VoidCallback? onShare;
  final bool isLiked;
  final int likeCount;
  final int commentCount;
  final List<Map<String, dynamic>> likedBy;

  /// Kept so older call sites still compile. Following lives on the profile and
  /// on the people cards, never between the name and the menu.
  final bool showFollow;
  final bool isFollowing;
  final VoidCallback? onFollow;

  final VoidCallback? onMore;
  final VoidCallback? onAuthorTap;
  final bool isOwnPost;

  Map<String, dynamic> get _author {
    final raw = post['profiles'];
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return const {};
  }

  String get _displayName {
    final name = (_author['display_name'] as String?)?.trim() ?? '';
    if (name.isNotEmpty) return name;
    return (_author['username'] as String?)?.trim() ?? '';
  }

  String get _username => (_author['username'] as String?)?.trim() ?? '';

  String get _authorId =>
      (_author['id'] as String?)?.trim() ??
      (post['author_id'] as String?)?.trim() ??
      '';

  String get _avatarUrl =>
      (avatarPublicUrl(_author['avatar_path'] as String?))?.trim() ?? '';

  String get _body => (post['body'] as String?) ?? '';

  String? get _imageUrl {
    final url = postImagePublicUrl(
        (post['image_path'] ?? post['image_url']) as String?);
    return (url == null || url.trim().isEmpty) ? null : url.trim();
  }

  /// Time reads as how long ago, not as a date stamp. Arabic counts in its
  /// own grammar: one, two, a few, and then the plain noun.
  String _relativeTime(AppLocalizations l10n) {
    final raw = post['created_at'];
    if (raw is! String) return '';
    final date = DateTime.tryParse(raw)?.toLocal();
    if (date == null) return '';
    final diff = DateTime.now().difference(date);
    if (diff.isNegative || diff.inMinutes < 1) return l10n.t('justNow');
    if (diff.inMinutes < 60) {
      return _ago(l10n, diff.inMinutes, 'minutesAgo', 'دقيقة', 'دقيقتين',
          'دقائق', 'دقيقة');
    }
    if (diff.inHours < 24) {
      return _ago(
          l10n, diff.inHours, 'hoursAgo', 'ساعة', 'ساعتين', 'ساعات', 'ساعة');
    }
    if (diff.inDays < 30) {
      return _ago(l10n, diff.inDays, 'daysAgo', 'يوم', 'يومين', 'أيام', 'يوم');
    }
    return '${date.day}/${date.month}/${date.year}';
  }

  String _ago(AppLocalizations l10n, int n, String key, String one,
      String two, String few, String many) {
    if (!l10n.isArabic) return l10n.t(key).replaceAll('%s', '$n');
    if (n == 1) return 'من $one';
    if (n == 2) return 'من $two';
    if (n <= 10) return 'من $n $few';
    return 'من $n $many';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = avatarColorFor(_authorId);
    final time = _relativeTime(l10n);
    final imageUrl = _imageUrl;
    // call sites that do not track counters themselves still show the row's
    // real numbers instead of a hard zero
    final likes = likeCount > 0
        ? likeCount
        : ((post['like_count'] as num?)?.toInt() ?? 0);
    final comments = commentCount > 0
        ? commentCount
        : ((post['comment_count'] as num?)?.toInt() ?? 0);
    final cardColor = isDark ? AppColors.darkSurface : Colors.white;
    final borderColor =
        isDark ? AppColors.darkTintBorder : AppColors.lightTintBorder;

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 4, 14, 10),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color:
                AppColors.brandViolet.withValues(alpha: isDark ? 0.07 : 0.04),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 13, 14, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GestureDetector(
                      onTap: onAuthorTap,
                      child: Container(
                        width: 42,
                        height: 42,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                          image: _avatarUrl.isNotEmpty
                              ? DecorationImage(
                                  image: CachedNetworkImageProvider(_avatarUrl),
                                  fit: BoxFit.cover,
                                )
                              : null,
                        ),
                        child: _avatarUrl.isNotEmpty
                            ? null
                            : Text(
                                avatarInitialFor(_displayName),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: GestureDetector(
                        onTap: onAuthorTap,
                        behavior: HitTestBehavior.opaque,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    _displayName,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF1B2130),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (isOwnPost) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.brandViolet
                                          .withValues(alpha: 0.10),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      l10n.t('yourPost'),
                                      style: const TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.brandViolet,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (_username.isNotEmpty) ...[
                              const SizedBox(height: 1),
                              Text(
                                '@$_username',
                                textDirection: TextDirection.ltr,
                                textAlign: TextAlign.start,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF8A93A8),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                            if (time.isNotEmpty) ...[
                              const SizedBox(height: 1),
                              Text(
                                time,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: Color(0xFF9AA3B7),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: onMore,
                      borderRadius: BorderRadius.circular(20),
                      child: const Padding(
                        padding: EdgeInsets.all(5),
                        child: Icon(
                          Icons.more_horiz_rounded,
                          size: 20,
                          color: Color(0xFF6E7891),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_body.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    _body,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.55,
                      color: Color(0xFF1B2130),
                    ),
                  ),
                ],
                if (imageUrl != null) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: AspectRatio(
                      aspectRatio: 16 / 10,
                      child: CachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        placeholder: (context, url) => Container(
                          color: isDark
                              ? AppColors.darkChipTint
                              : AppColors.lightChipTint,
                        ),
                        errorWidget: (context, url, error) => Container(
                          color: isDark
                              ? AppColors.darkChipTint
                              : AppColors.lightChipTint,
                          alignment: Alignment.center,
                          child: const Icon(Icons.image_not_supported_outlined,
                              size: 22, color: Color(0xFF8A93A8)),
                        ),
                      ),
                    ),
                  ),
                ],
                // Faces only: the number lives once, in the action row below.
                if (likedBy.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _LikedByFaces(people: likedBy),
                ],
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: _PostAction(
                        icon: isLiked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        active: isLiked,
                        count: likes,
                        onTap: onLike,
                        popOnActivate: true,
                      ),
                    ),
                    Expanded(
                      child: _PostAction(
                        icon: Icons.mode_comment_outlined,
                        count: comments,
                        onTap: onComment ?? onTap,
                      ),
                    ),
                    Expanded(
                      child: _PostAction(
                        icon: Icons.ios_share_rounded,
                        label: l10n.t('share'),
                        onTap: onShare ?? onTap,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One of the three equal targets under a post. It is a button: it reacts on
/// press, and the count slides to its new value instead of snapping.
class _PostAction extends StatelessWidget {
  const _PostAction({
    required this.icon,
    this.count,
    this.label,
    this.onTap,
    this.active = false,
    this.popOnActivate = false,
  });

  final IconData icon;
  final int? count;
  final String? label;
  final VoidCallback? onTap;
  final bool active;
  final bool popOnActivate;

  @override
  Widget build(BuildContext context) {
    final fg = active ? AppColors.brandViolet : const Color(0xFF5B6478);
    final text = label ?? (count == null ? '' : '$count');
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: active && popOnActivate ? 1.12 : 1,
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutBack,
                child: Icon(icon, size: 19, color: fg),
              ),
              if (text.isNotEmpty) ...[
                const SizedBox(width: 6),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SizeTransition(
                      sizeFactor: animation,
                      axis: Axis.horizontal,
                      child: child,
                    ),
                  ),
                  child: Text(
                    text,
                    key: ValueKey<String>(text),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LikedByFaces extends StatelessWidget {
  const _LikedByFaces({required this.people});

  final List<Map<String, dynamic>> people;

  @override
  Widget build(BuildContext context) {
    final shown = people.take(3).toList();
    return SizedBox(
      height: 22,
      width: 22.0 + (shown.length - 1) * 14,
      child: Stack(
        children: [
          for (var i = 0; i < shown.length; i++)
            PositionedDirectional(
              start: i * 14.0,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: avatarColorFor(shown[i]['id']?.toString()),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                alignment: Alignment.center,
                child: Text(
                  avatarInitialFor(
                      (shown[i]['display_name'] ?? shown[i]['username'])
                          ?.toString()),
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
