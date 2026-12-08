import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/utils/storage_urls.dart';

/// Horizontal stories strip (spec §10/§11). Shows only real stories from
/// the backend — when [stories] is empty, only the "Your Story" tile shows.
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

    return SizedBox(
      height: 96,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: stories.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return _StoryTile(
              label: l10n.yourStory,
              onTap: onAddStory,
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: theme.colorScheme.secondaryContainer,
                    child: Icon(
                      Icons.person_outline,
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: theme.scaffoldBackgroundColor,
                          width: 2,
                        ),
                      ),
                      child: const Icon(
                        Icons.add,
                        size: 14,
                        color: Colors.white,
                      ),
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
          final username =
              (profileMap['username'] as String?)?.trim() ?? '';
          final avatarUrl =
              (avatarPublicUrl(profileMap['avatar_path'] as String?))?.trim() ?? '';
          final storyId = story['id']?.toString() ?? '';

          return _StoryTile(
            label: username,
            onTap: () {
              if (storyId.isNotEmpty) onViewStory(storyId);
            },
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: theme.colorScheme.primary,
                  width: 2,
                ),
              ),
              child: CircleAvatar(
                radius: 26,
                backgroundColor: theme.colorScheme.secondaryContainer,
                backgroundImage: avatarUrl.isNotEmpty
                    ? CachedNetworkImageProvider(avatarUrl)
                    : null,
                child: avatarUrl.isEmpty
                    ? Text(
                        username.isNotEmpty
                            ? username[0].toUpperCase()
                            : '?',
                        style: TextStyle(
                          color: theme.colorScheme.onSecondaryContainer,
                          fontWeight: FontWeight.bold,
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
    required this.child,
    required this.onTap,
  });

  final String label;
  final Widget child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            child,
            const SizedBox(height: 4),
            SizedBox(
              width: 64,
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
