import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/utils/storage_urls.dart';

/// A single feed post (spec §10). Parses defensively — any missing field
/// falls back to an empty string / no image instead of crashing.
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

  String get _avatarUrl => (avatarPublicUrl(_author['avatar_path'] as String?))?.trim() ?? '';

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
    final date = _formatDate();

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: theme.colorScheme.secondaryContainer,
                  backgroundImage: _avatarUrl.isNotEmpty
                      ? CachedNetworkImageProvider(_avatarUrl)
                      : null,
                  child: _avatarUrl.isEmpty
                      ? Text(
                          _displayName.isNotEmpty
                              ? _displayName[0].toUpperCase()
                              : '?',
                          style: TextStyle(
                            color: theme.colorScheme.onSecondaryContainer,
                            fontWeight: FontWeight.bold,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _displayName,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (_username.isNotEmpty || date.isNotEmpty)
                        // The handle and date read left to right even inside an
                        // RTL layout, otherwise the @ jumps to the far end.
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
              ],
            ),
            if (_body.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(_body, style: theme.textTheme.bodyMedium),
            ],
            if (_imageUrl != null) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: CachedNetworkImage(
                  imageUrl: _imageUrl!,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(
                    height: 200,
                    color: theme.colorScheme.secondaryContainer,
                  ),
                  errorWidget: (context, url, error) => Container(
                    height: 120,
                    color: theme.colorScheme.secondaryContainer,
                    alignment: Alignment.center,
                    child: const Icon(Icons.broken_image_outlined),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton.icon(
                  style: _counterStyle(theme),
                  onPressed: onLike,
                  icon: Icon(
                    isLiked ? Icons.favorite : Icons.favorite_border,
                    size: 20,
                    color: isLiked ? Colors.red : null,
                  ),
                  label: Text('$likeCount'),
                ),
                TextButton.icon(
                  style: _counterStyle(theme),
                  onPressed: onComment,
                  icon: const Icon(Icons.chat_bubble_outline, size: 20),
                  label: Text('$commentCount'),
                ),
                TextButton.icon(
                  style: _counterStyle(theme),
                  onPressed: () {
                    final text = _username.isNotEmpty
                        ? 'MuRex post by @$_username'
                        : 'MuRex post';
                    Clipboard.setData(ClipboardData(text: text));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n.t('share'))),
                    );
                  },
                  icon: const Icon(Icons.share_outlined, size: 20),
                  label: Text(l10n.share),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Counters and the share label sit in the normal text colour: blue is
  /// reserved for the primary action, so it keeps its meaning.
  ButtonStyle _counterStyle(ThemeData theme) => TextButton.styleFrom(
        foregroundColor: theme.colorScheme.onSurfaceVariant,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(0, 36),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      );
}
