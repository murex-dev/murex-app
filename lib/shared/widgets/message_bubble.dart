import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'shimmer.dart';

/// One chat bubble. Own messages sit on the right in the accent colour, the
/// other side on a neutral surface, with an optional quoted reply and a row of
/// reaction chips underneath.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.body,
    required this.time,
    required this.isMine,
    this.replyPreview,
    this.reactions = const {},
    this.deleted = false,
    this.onLongPress,
    this.onReactionTap,
    this.imageUrl,
    this.read = false,
  });

  /// Reaction tokens the app knows, rendered as icons rather than emoji.
  static const reactionIcons = <String, IconData>{
    'like': Icons.thumb_up_alt_outlined,
    'love': Icons.favorite_border,
    'laugh': Icons.sentiment_very_satisfied_outlined,
    'wow': Icons.mood_outlined,
    'sad': Icons.sentiment_dissatisfied_outlined,
    'angry': Icons.sentiment_very_dissatisfied_outlined,
  };

  final String body;
  final String time;
  final bool isMine;
  final String? replyPreview;
  final Map<String, int> reactions;
  final bool deleted;

  /// A signed URL for a chat image. The database stores the bucket path; the
  /// screen resolves it before the bubble ever sees it.
  final String? imageUrl;

  /// Whether the other side has read this message: the app knows it from
  /// conversation_members.last_read_at, so it shows a second tick rather than
  /// claiming a delivery it cannot see.
  final bool read;
  final VoidCallback? onLongPress;
  final void Function(String reaction)? onReactionTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    // The app theme leaves the Material 3 surface roles at their defaults, so
    // the bubble uses the palette's own neutral instead of a role that can
    // come back transparent.
    final neutral = isDark ? AppColors.darkChipTint : const Color(0xFFE4EAFB);
    final bubbleBorder =
        isDark ? AppColors.darkTintBorder : const Color(0xFFD8E0F6);
    final foreground = isMine ? Colors.white : theme.colorScheme.onSurface;
    final muted = isMine ? Colors.white70 : theme.colorScheme.onSurfaceVariant;

    final bubble = Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        gradient: isMine ? AppColors.brandGradient : null,
        color: isMine ? null : neutral,
        border: isMine ? null : Border.all(color: bubbleBorder),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(20),
          topRight: const Radius.circular(20),
          bottomLeft: Radius.circular(isMine ? 20 : 6),
          bottomRight: Radius.circular(isMine ? 6 : 20),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (replyPreview != null && replyPreview!.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: isMine
                    ? const Color(0x26000000)
                    : theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                replyPreview!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ),
          if (imageUrl != null && imageUrl!.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: CachedNetworkImage(
                imageUrl: imageUrl!,
                width: 220,
                fit: BoxFit.cover,
                placeholder: (context, url) =>
                    const ShimmerBox(height: 140, radius: 12),
                errorWidget: (context, url, error) => Container(
                  width: 220,
                  height: 120,
                  color: theme.colorScheme.surfaceContainerHighest,
                  alignment: Alignment.center,
                  child: const Icon(Icons.broken_image_outlined),
                ),
              ),
            ),
          if (imageUrl != null && imageUrl!.isNotEmpty && body.isNotEmpty)
            const SizedBox(height: 6),
          if (body.isNotEmpty)
            Text(
              body,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: foreground,
                fontStyle: deleted ? FontStyle.italic : FontStyle.normal,
              ),
            ),
          if (time.isNotEmpty) ...[
            const SizedBox(height: 2),
            Align(
              alignment: Alignment.centerRight,
              // widthFactor 1 keeps the bubble as wide as its text: without it
              // this Align filled the row and every bubble ran the full width
              widthFactor: 1,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    time,
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                  if (read) ...[
                    const SizedBox(width: 4),
                    Icon(Icons.done_all_rounded, size: 13, color: muted),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );

    // The bubble is as wide as its text and no wider. Sizing it from the screen
    // width instead of the row it sits in gave every message a full-width box
    // with dead space inside, which reads as a wall rather than a thread.
    return Column(
      crossAxisAlignment:
          isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onLongPress: onLongPress,
          child: Align(
            alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final limit = constraints.maxWidth * 0.78;
                return ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: limit),
                  child: bubble,
                );
              },
            ),
          ),
        ),
        if (reactions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 6, left: 4, right: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: reactions.entries.map((entry) {
                final icon = reactionIcons[entry.key] ?? Icons.circle_outlined;
                return Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: onReactionTap == null
                        ? null
                        : () => onReactionTap!(entry.key),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: neutral,
                        border: Border.all(color: theme.dividerColor),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, size: 14),
                          if (entry.value > 1) ...[
                            const SizedBox(width: 3),
                            Text(
                              '${entry.value}',
                              style: theme.textTheme.labelSmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
      ],
    );
  }
}
