import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/auth_service.dart';
import '../../core/services/supabase_client.dart';
import '../../core/localization/app_localizations.dart';
import '../../shared/widgets/empty_state.dart';
import '../../core/utils/storage_urls.dart';
import '../../core/errors/failure_text.dart';

/// Story viewer (spec §11): image or text, author + date, records a
/// view in `story_views`, and lets the owner delete their own story.
class StoryViewerScreen extends ConsumerStatefulWidget {
  const StoryViewerScreen({super.key, required this.storyId});

  final String storyId;

  @override
  ConsumerState<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends ConsumerState<StoryViewerScreen> {
  Future<Map<String, dynamic>?>? _storyFuture;
  bool _viewRecorded = false;

  @override
  void initState() {
    super.initState();
    _storyFuture = _loadStory();
  }

  Future<Map<String, dynamic>?> _loadStory() async {
    try {
      final row = await SupabaseService.client
          .from('stories')
          .select(
              '*, profiles!stories_author_id_fkey(display_name, username, avatar_path)')
          .eq('id', widget.storyId)
          .maybeSingle();
      if (row == null) return null;
      final story = Map<String, dynamic>.from(row as Map);
      // the stories bucket is private, so a stored path is not loadable:
      // sign it before the image widget sees it
      final signed = await storyImageUrl(story['image_path'] as String?);
      if (signed != null) story['image_url'] = signed;
      _recordView(story);
      return story;
    } catch (_) {
      return null;
    }
  }

  Future<void> _recordView(Map<String, dynamic> story) async {
    if (_viewRecorded) return;
    _viewRecorded = true;
    final viewerId = AuthService().currentUser?.id;
    if (viewerId == null) return;
    try {
      await SupabaseService.client.from('story_views').insert({
        'story_id': widget.storyId,
        'viewer_id': viewerId,
      });
    } catch (_) {
      // View recording is best-effort; ignore failures.
    }
  }

  Future<void> _deleteStory() async {
    try {
      await SupabaseService.client
          .from('stories')
          .delete()
          .eq('id', widget.storyId);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(failureText(context, e)),
          ),
        );
      }
    }
  }

  String _formatDate(dynamic raw) {
    if (raw is! String) return '';
    final date = DateTime.tryParse(raw);
    if (date == null) return '';
    return '${date.day}/${date.month}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final myId = AuthService().currentUser?.id ?? '';

    return Scaffold(
      appBar: AppBar(title: Text(l10n.stories)),
      body: FutureBuilder<Map<String, dynamic>?>(
        future: _storyFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final story = snapshot.data;
          if (story == null) {
            return EmptyState(
              icon: Icons.image_not_supported_outlined,
              title: l10n.t('noStoriesYet'),
              subtitle: l10n.t('noStoriesYetDesc'),
            );
          }
          final profile = story['profiles'];
          final profileMap = profile is Map
              ? Map<String, dynamic>.from(profile)
              : <String, dynamic>{};
          final authorName = (profileMap['display_name'] as String?)?.trim() ??
              (profileMap['username'] as String?)?.trim() ??
              '';
          final text = (story['text'] as String?)?.trim() ?? '';
          final imageUrl = (story['image_url'] as String?)?.trim() ?? '';
          final isMine = story['author_id']?.toString() == myId;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (authorName.isNotEmpty)
                            Text(
                              authorName,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          Text(
                            _formatDate(story['created_at']),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isMine)
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        tooltip: l10n.t('delete'),
                        onPressed: _deleteStory,
                      ),
                  ],
                ),
              ),
              Expanded(
                child: imageUrl.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.contain,
                        placeholder: (context, url) => const Center(
                          child: CircularProgressIndicator(),
                        ),
                        errorWidget: (context, url, error) => Center(
                          child: Text(
                            text.isNotEmpty ? text : l10n.t('noStoriesYet'),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text(
                            text,
                            style: theme.textTheme.headlineSmall,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
              ),
              if (imageUrl.isNotEmpty && text.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    text,
                    style: theme.textTheme.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
