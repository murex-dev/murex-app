import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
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

    return SizedBox(
      height: 104,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        itemCount: stories.length + 1,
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

          final story = stories[index - 1];
          final profile = story['profiles'];
          final profileMap = profile is Map
              ? Map<String, dynamic>.from(profile)
              : <String, dynamic>{};
          final username = (profileMap['username'] as String?)?.trim() ?? '';
          final avatarUrl =
              (avatarPublicUrl(profileMap['avatar_path'] as String?))?.trim() ??
                  '';
          final storyId = story['id']?.toString() ?? '';

          return _StoryTile(
            label: username,
            onTap: () {
              if (storyId.isNotEmpty) onViewStory(storyId);
            },
            child: GradientRing(
              size: 62,
              thickness: 2.5,
              child: CircleAvatar(
                backgroundColor: isDark
                    ? AppColors.darkChipTint
                    : AppColors.lightChipTint,
                backgroundImage: avatarUrl.isNotEmpty
                    ? CachedNetworkImageProvider(avatarUrl)
                    : null,
                child: avatarUrl.isEmpty
                    ? Text(
                        username.isNotEmpty ? username[0].toUpperCase() : '?',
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
      padding: const EdgeInsets.symmetric(horizontal: 7),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(width: 62, height: 62, child: Center(child: child)),
            const SizedBox(height: 6),
            SizedBox(
              width: 68,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 11,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
