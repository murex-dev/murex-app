import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'shimmer.dart';

/// One comment row, shared by the post details screen and anything else that
/// lists comments, so the same grammar is used everywhere: avatar, name,
/// time, body, and the reply and like actions under it.
class CommentRow extends StatelessWidget {
  const CommentRow({
    super.key,
    required this.name,
    required this.body,
    required this.timeLabel,
    this.avatarUrl,
    this.replyToName,
    this.onReply,
    this.onLike,
    this.likeCount = 0,
    this.liked = false,
    this.isReply = false,
  });

  final String name;
  final String body;
  final String timeLabel;
  final String? avatarUrl;
  final String? replyToName;
  final VoidCallback? onReply;
  final VoidCallback? onLike;
  final int likeCount;
  final bool liked;
  final bool isReply;

  @override
  Widget build(BuildContext context) {
    final size = isReply ? 32.0 : 42.0;
    final initial = name.isNotEmpty ? name.characters.first : '?';
    return Padding(
      padding: EdgeInsetsDirectional.only(
        top: isReply ? 8 : 12,
        bottom: 2,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GradientRing(
            size: size,
            thickness: 1.8,
            spin: false,
            child: CircleAvatar(
              radius: size / 2 - 2.5,
              backgroundColor: AppColors.lightTint,
              backgroundImage: (avatarUrl ?? '').isNotEmpty
                  ? NetworkImage(avatarUrl!)
                  : null,
              child: (avatarUrl ?? '').isEmpty
                  ? Text(
                      initial,
                      style: TextStyle(
                        fontSize: isReply ? 11 : 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.brandBlue,
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isReply ? 12.5 : 13.5,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF1B2130),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      timeLabel,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF8A93A8),
                      ),
                    ),
                  ],
                ),
                if ((replyToName ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Text(
                      'ردًا على $replyToName',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.brandViolet,
                      ),
                    ),
                  ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: TextStyle(
                    fontSize: isReply ? 13.5 : 14.5,
                    height: 1.5,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF232A38),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    _Action(
                      icon: Icons.reply_rounded,
                      label: 'رد',
                      onTap: onReply,
                    ),
                    const SizedBox(width: 14),
                    _Action(
                      icon: liked
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      label: '$likeCount',
                      active: liked,
                      onTap: onLike,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.brandViolet : const Color(0xFF6E7891);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
        child: Row(
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
