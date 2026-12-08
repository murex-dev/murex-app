import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/avatar_palette.dart';
import '../../core/utils/storage_urls.dart';

/// A single feed post. Parses defensively: any missing field falls back to an
/// empty string or no image instead of crashing.
class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    this.onTap,
    this.onLike,
    this.onComment,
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
  final bool isLiked;
  final int likeCount;
  final int commentCount;
  final List<Map<String, dynamic>> likedBy;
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

  String _formatDate() {
    final raw = post['created_at'];
    if (raw is! String) return '';
    final date = DateTime.tryParse(raw);
    if (date == null) return '';
    return '${date.day}/${date.month}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = avatarColorFor(_authorId);
    final date = _formatDate();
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
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: onAuthorTap,
                      child: Container(
                        width: 44,
                        height: 44,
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
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: InkWell(
                        onTap: onAuthorTap,
                        borderRadius: BorderRadius.circular(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _displayName,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF1B2130),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (_username.isNotEmpty || date.isNotEmpty)
                              Text(
                                [
                                  if (_username.isNotEmpty) '@$_username',
                                  if (date.isNotEmpty) date,
                                ].join(' · '),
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
                        ),
                      ),
                    ),
                    if (showFollow && onFollow != null) ...[
                      _FollowPill(isFollowing: isFollowing, onTap: onFollow!),
                      const SizedBox(width: 4),
                    ],
                    InkWell(
                      onTap: onMore,
                      borderRadius: BorderRadius.circular(20),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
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
                if (likedBy.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _LikedByRow(people: likedBy, l10n: l10n),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    _ActionPill(
                      isLike: true,
                      liked: isLiked,
                      label: '$likes',
                      onTap: onLike,
                    ),
                    const SizedBox(width: 8),
                    _ActionPill(
                      icon: Icons.mode_comment_outlined,
                      label: '$comments',
                      onTap: onComment,
                    ),
                    const Spacer(),
                    _ActionPill(
                      icon: Icons.ios_share_rounded,
                      label: l10n.t('share'),
                      onTap: onTap,
                      subtle: true,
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

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    this.icon,
    required this.label,
    this.onTap,
    this.isLike = false,
    this.liked = false,
    this.subtle = false,
  });

  final IconData? icon;
  final String label;
  final VoidCallback? onTap;
  final bool isLike;
  final bool liked;
  final bool subtle;

  @override
  Widget build(BuildContext context) {
    final active = isLike && liked;
    final fg = active ? AppColors.brandViolet : const Color(0xFF5B6478);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? AppColors.brandViolet.withValues(alpha: 0.10)
              : AppColors.lightTint,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active
                ? AppColors.brandViolet.withValues(alpha: 0.25)
                : AppColors.lightTintBorder,
          ),
        ),
        child: Row(
          children: [
            if (isLike)
              Opacity(
                opacity: active ? 1 : 0.6,
                child: Image.asset(
                  AppConstants.logoAsset,
                  width: 16,
                  height: 16,
                  errorBuilder: (context, error, stack) => Icon(
                    Icons.local_fire_department_rounded,
                    size: 15,
                    color: fg,
                  ),
                ),
              )
            else
              Icon(icon, size: 15, color: fg),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LikedByRow extends StatelessWidget {
  const _LikedByRow({required this.people, required this.l10n});

  final List<Map<String, dynamic>> people;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final shown = people.take(3).toList();
    return Row(
      children: [
        SizedBox(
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
        ),
        const SizedBox(width: 8),
        Text(
          l10n.t('likedByCount').replaceAll('%s', '${people.length}'),
          style: const TextStyle(fontSize: 11, color: Color(0xFF8A93A8)),
        ),
      ],
    );
  }
}

class _FollowPill extends StatelessWidget {
  const _FollowPill({required this.isFollowing, required this.onTap});

  final bool isFollowing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          gradient: isFollowing ? null : AppColors.brandGradient,
          color: isFollowing ? Colors.white : null,
          borderRadius: BorderRadius.circular(20),
          border: isFollowing
              ? Border.all(color: AppColors.lightTintBorder)
              : null,
        ),
        child: Text(
          isFollowing ? 'متابَع' : 'متابعة',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: isFollowing ? const Color(0xFF5B6478) : Colors.white,
          ),
        ),
      ),
    );
  }
}
