import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/storage_urls.dart';
import 'shimmer.dart';

/// A single feed post. Parses defensively — any missing field falls back to
/// an empty string / no image instead of crashing.
class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    required this.onTap,
    this.onLike,
    this.onComment,
    this.isLiked = false,
    this.likeCount = 0,
    this.commentCount = 0,
  });

  final Map<String, dynamic> post;
  final VoidCallback onTap;
  final VoidCallback? onLike;
  final VoidCallback? onComment;
  final bool isLiked;
  final int likeCount;
  final int commentCount;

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

  String get _avatarUrl =>
      (avatarPublicUrl(_author['avatar_path'] as String?))?.trim() ?? '';

  String get _body => (post['body'] as String?) ?? '';

  String? get _imageUrl {
    // the schema stores a bucket-relative path (image_path); older rows may
    // still carry a full URL, so accept both and resolve to something usable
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
    final date = _formatDate();
    final cardColor = isDark ? AppColors.darkSurface : Colors.white;
    final borderColor =
        isDark ? AppColors.darkTintBorder : AppColors.lightTintBorder;

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 4, 14, 10),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: AppColors.brandViolet.withValues(alpha: isDark ? 0.10 : 0.06),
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
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GradientRing(
                      size: 50,
                      thickness: 2,
                      child: CircleAvatar(
                        backgroundColor: isDark
                            ? AppColors.darkChipTint
                            : AppColors.lightChipTint,
                        backgroundImage: _avatarUrl.isNotEmpty
                            ? CachedNetworkImageProvider(_avatarUrl)
                            : null,
                        child: _avatarUrl.isEmpty
                            ? Text(
                                _displayName.isNotEmpty
                                    ? _displayName[0].toUpperCase()
                                    : '?',
                                style: TextStyle(
                                  color: isDark
                                      ? AppColors.darkPrimaryText
                                      : AppColors.lightPrimaryText,
                                  fontWeight: FontWeight.w700,
                                ),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _displayName,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (_username.isNotEmpty || date.isNotEmpty)
                            // The handle and date read left to right even inside
                            // an RTL layout, otherwise the @ jumps to the end.
                            Text(
                              [
                                if (_username.isNotEmpty) '@$_username',
                                if (date.isNotEmpty) date,
                              ].join(' · '),
                              textDirection: TextDirection.ltr,
                              textAlign: TextAlign.start,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                    Icon(Icons.more_horiz_rounded,
                        size: 20, color: theme.colorScheme.onSurfaceVariant),
                  ],
                ),
                if (_body.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(_body,
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.6)),
                ],
                if (_imageUrl != null) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: CachedNetworkImage(
                      imageUrl: _imageUrl!,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => const ShimmerBox(
                        height: 180,
                        radius: 14,
                      ),
                      errorWidget: (context, url, error) => Container(
                        height: 120,
                        decoration: const BoxDecoration(
                          gradient: AppColors.brandGradientSoft,
                        ),
                        alignment: Alignment.center,
                        child: const Icon(Icons.image_outlined,
                            color: AppColors.brandViolet),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _CounterChip(
                      icon: isLiked
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      label: '$likeCount',
                      onTap: onLike,
                      tint: isLiked
                          ? (isDark
                              ? AppColors.darkRoseTint
                              : AppColors.lightRoseTint)
                          : null,
                      color: isLiked
                          ? const Color(0xFFEC4899)
                          : theme.colorScheme.onSurfaceVariant,
                      animate: isLiked,
                    ),
                    _CounterChip(
                      icon: Icons.chat_bubble_outline_rounded,
                      label: '$commentCount',
                      onTap: onComment,
                      color: AppColors.brandBlue,
                      tint: isDark
                          ? const Color(0xFF152036)
                          : const Color(0xFFEFF6FF),
                    ),
                    _CounterChip(
                      icon: Icons.ios_share_rounded,
                      label: l10n.share,
                      color: AppColors.brandViolet,
                      tint: isDark
                          ? const Color(0xFF1E1733)
                          : const Color(0xFFF5F3FF),
                      onTap: () {
                        final text = _username.isNotEmpty
                            ? 'MuRex post by @$_username'
                            : 'MuRex post';
                        Clipboard.setData(ClipboardData(text: text));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(l10n.t('share'))),
                        );
                      },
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

/// A pill with an icon and a count. Tapping it gives a small press feedback
/// so the row feels alive rather than printed on the screen.
class _CounterChip extends StatefulWidget {
  const _CounterChip({
    required this.icon,
    required this.label,
    required this.color,
    this.tint,
    this.onTap,
    this.animate = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color? tint;
  final VoidCallback? onTap;
  final bool animate;

  @override
  State<_CounterChip> createState() => _CounterChipState();
}

class _CounterChipState extends State<_CounterChip> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnimatedScale(
      scale: _pressed ? 0.94 : 1.0,
      duration: const Duration(milliseconds: 110),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: widget.tint ?? theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            onTap: widget.onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedScale(
                    scale: widget.animate ? 1.12 : 1.0,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutBack,
                    child: Icon(widget.icon, size: 16, color: widget.color),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    widget.label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: widget.color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
