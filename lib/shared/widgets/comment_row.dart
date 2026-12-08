import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/avatar_palette.dart';

/// One comment row, shared by the post details screen and anything else that
/// lists comments. Accounts get a stable colour from their id and a different
/// treatment at root and reply level, so a thread reads as several people
/// rather than one repeated unit.
class CommentRow extends StatelessWidget {
  const CommentRow({
    super.key,
    required this.name,
    required this.body,
    required this.timeLabel,
    this.accountId,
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
  final String? accountId;
  final String? avatarUrl;
  final String? replyToName;
  final VoidCallback? onReply;
  final VoidCallback? onLike;
  final int likeCount;
  final bool liked;
  final bool isReply;

  @override
  Widget build(BuildContext context) {
    final accent = avatarColorFor(accountId);
    final size = isReply ? 30.0 : 40.0;
    final hasAvatar = (avatarUrl ?? '').isNotEmpty;

    return Padding(
      padding: EdgeInsetsDirectional.only(top: isReply ? 8 : 12, bottom: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              // roots carry the account's colour solid, replies wear it as a
              // tint, so the same person is recognisable without repeating
              color: isReply ? accent.withValues(alpha: 0.14) : accent,
              shape: BoxShape.circle,
              image: hasAvatar
                  ? DecorationImage(
                      image: NetworkImage(avatarUrl!), fit: BoxFit.cover)
                  : null,
            ),
            child: hasAvatar
                ? null
                : Text(
                    avatarInitialFor(name),
                    style: TextStyle(
                      fontSize: isReply ? 11.5 : 15,
                      fontWeight: FontWeight.w800,
                      color: isReply ? accent : Colors.white,
                    ),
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
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: accent,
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
                const SizedBox(height: 5),
                Row(
                  children: [
                    _Action(
                      icon: Icons.reply_rounded,
                      label: 'رد',
                      onTap: onReply,
                    ),
                    const SizedBox(width: 14),
                    _Action(
                      isLike: true,
                      liked: liked,
                      label: '$likeCount',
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
    this.icon,
    required this.label,
    this.onTap,
    this.isLike = false,
    this.liked = false,
  });

  final IconData? icon;
  final String label;
  final VoidCallback? onTap;
  final bool isLike;
  final bool liked;

  @override
  Widget build(BuildContext context) {
    final color = liked ? AppColors.brandViolet : const Color(0xFF6E7891);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
        child: Row(
          children: [
            if (isLike)
              Opacity(
                opacity: liked ? 1 : 0.6,
                child: Image.asset(
                  AppConstants.logoAsset,
                  width: 15,
                  height: 15,
                  errorBuilder: (context, error, stack) => Icon(
                    Icons.local_fire_department_rounded,
                    size: 14,
                    color: color,
                  ),
                ),
              )
            else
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
