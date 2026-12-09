import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/avatar_palette.dart';
import '../../core/utils/storage_urls.dart';
import 'shimmer.dart';

/// The stories strip: my own story first, then everyone else's, each one
/// wrapped in the brand ring so the row reads as something to tap.
class StoriesBar extends StatelessWidget {
  const StoriesBar({
    super.key,
    required this.stories,
    required this.onAddStory,
    required this.onViewStory,
  });

  final List<Map<String, dynamic>> stories;
  final VoidCallback onAddStory;
  final void Function(String storyId) onViewStory;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Five tiles is what fits a phone row without cutting a circle in half:
    // your own story plus the four most recent. The rest stay behind «الكل».
    final shown = stories.take(4).toList();
    return SizedBox(
      height: 112,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        itemCount: shown.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return _StoryTile(
              label: l10n.yourStory,
              onTap: onAddStory,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                    backgroundColor: isDark
                        ? AppColors.darkChipTint
                        : AppColors.lightChipTint,
                    child: Icon(
                      Icons.person_outline,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        gradient: AppColors.brandGradient,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: theme.scaffoldBackgroundColor,
                          width: 2,
                        ),
                      ),
                      child:
                          const Icon(Icons.add, size: 14, color: Colors.white),
                    ),
                  ),
                ],
              ),
            );
          }

          final story = shown[index - 1];
          final profile = story['profiles'];
          final profileMap = profile is Map
              ? Map<String, dynamic>.from(profile)
              : <String, dynamic>{};
          final username = (profileMap['username'] as String?)?.trim() ?? '';
          final displayName =
              (profileMap['display_name'] as String?)?.trim() ?? '';
          final label =
              shortName(displayName.isNotEmpty ? displayName : username);
          final avatarUrl =
              (avatarPublicUrl(profileMap['avatar_path'] as String?))?.trim() ??
                  '';
          final storyId = story['id']?.toString() ?? '';

          return _StoryTile(
            label: label,
            onTap: () {
              if (storyId.isNotEmpty) onViewStory(storyId);
            },
            child: GradientRing(
              size: 52,
              thickness: 2.5,
              // A missing picture gets a designed monogram in the account's own
              // colour, never a bare Latin letter on a grey circle.
              child: CircleAvatar(
                backgroundColor: avatarColorFor(profileMap['id']?.toString()),
                backgroundImage: avatarUrl.isNotEmpty
                    ? CachedNetworkImageProvider(avatarUrl)
                    : null,
                child: avatarUrl.isEmpty
                    ? Text(
                        avatarInitialFor(label),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      )
                    : null,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _StoryTile extends StatelessWidget {
  const _StoryTile({
    required this.label,
    required this.onTap,
    required this.child,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(width: 58, height: 58, child: Center(child: child)),
            const SizedBox(height: 6),
            Flexible(
              child: SizedBox(
                width: 62,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 10,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Two words at most: a tile label is not the place for a whole name, and a
/// fragment of a long Arabic name reads like somebody else's.
String shortName(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  return parts.take(2).join(' ');
}
