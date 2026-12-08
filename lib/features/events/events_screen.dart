import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/failure_text.dart';
import '../../core/services/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_text.dart';
import '../../core/utils/storage_urls.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/loading_skeleton.dart';

/// Events, projects and happenings the community is running. Published from
/// the admin side, so this screen reads and never writes.
///
/// Until the events table exists on the database, the screen says so instead of
/// showing an empty page: an empty page would read as "nothing is happening",
/// which is a different and wrong answer.
class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key});

  @override
  ConsumerState<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends ConsumerState<EventsScreen> {
  Future<List<Map<String, dynamic>>>? _future;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _error = null;
      _future = _load();
    });
  }

  Future<List<Map<String, dynamic>>> _load() async {
    try {
      final rows = await SupabaseService.client
          .from('events')
          .select()
          .eq('status', 'published')
          .filter('deleted_at', 'is', null)
          .order('starts_at', ascending: true)
          .limit(60);
      final events = (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();

      // covers live in a private bucket: resolve a short-lived URL per row
      for (final event in events) {
        final path = (event['cover_path'] as String?)?.trim() ?? '';
        if (path.isEmpty) continue;
        final signed = await signedStorageUrl(AppConstants.coversBucket, path);
        if (signed != null) event['cover_url'] = signed;
      }
      return events;
    } catch (error) {
      _error = error;
      rethrow;
    }
  }

  String _t(String arabic, String english) =>
      Localizations.localeOf(context).languageCode == 'ar' ? arabic : english;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 12, 2),
          child: Row(
            children: [
              Text(
                _t('الفعاليات', 'Events'),
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              IconButton(
                tooltip: _t('تحديث', 'Refresh'),
                icon: const Icon(Icons.refresh_rounded),
                onPressed: _reload,
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              _reload();
              await _future;
            },
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const LoadingSkeleton();
                }
                if (snapshot.hasError || _error != null) {
                  return ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      const SizedBox(height: 60),
                      Icon(
                        Icons.event_busy_rounded,
                        size: 44,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        failureText(context, _error ?? snapshot.error),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 16),
                      Center(
                        child: FilledButton.tonal(
                          onPressed: _reload,
                          child: Text(_t('حاول تاني', 'Try again')),
                        ),
                      ),
                    ],
                  );
                }
                final events = snapshot.data ?? const <Map<String, dynamic>>[];
                if (events.isEmpty) {
                  return ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      const SizedBox(height: 40),
                      EmptyState(
                        icon: Icons.event_available_rounded,
                        title: _t('مفيش فعاليات لسه', 'No events yet'),
                        subtitle: _t(
                          'الفعاليات اللي بتنزلها إدارة MuRex هتظهر هنا.',
                          'Events published by the MuRex team will show up here.',
                        ),
                      ),
                    ],
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
                  itemCount: events.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) => _EventCard(
                    event: events[index],
                    onOpen: () => _openLink(events[index]),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  void _openLink(Map<String, dynamic> event) {
    final link = (event['link_url'] as String?)?.trim() ?? '';
    if (link.isEmpty) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(link)),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event, required this.onOpen});

  final Map<String, dynamic> event;
  final VoidCallback onOpen;

  String _t(BuildContext context, String arabic, String english) =>
      Localizations.localeOf(context).languageCode == 'ar' ? arabic : english;

  String _kindLabel(BuildContext context) {
    switch (event['kind']?.toString()) {
      case 'project':
        return _t(context, 'مشروع', 'Project');
      case 'happening':
        return _t(context, 'حدث جاري', 'Happening');
      default:
        return _t(context, 'فعالية', 'Event');
    }
  }

  String _when(BuildContext context) {
    final start = DateTime.tryParse((event['starts_at'] as String?) ?? '');
    if (start == null) return '';
    return friendlyDate(context, start);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = (event['title'] as String?)?.trim() ?? '';
    final body = (event['body'] as String?)?.trim() ?? '';
    final location = (event['location'] as String?)?.trim() ?? '';
    final online = event['is_online'] == true;
    final cover = (event['cover_url'] as String?)?.trim() ?? '';

    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.lightTintBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (cover.isNotEmpty)
              CachedNetworkImage(
                imageUrl: cover,
                height: 132,
                width: double.infinity,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => const SizedBox.shrink(),
              ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.lightTint,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _kindLabel(context),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.lightAccent,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (online)
                        Row(
                          children: [
                            const Icon(Icons.videocam_outlined,
                                size: 14, color: AppColors.brandBlue),
                            const SizedBox(width: 4),
                            Text(
                              _t(context, 'أونلاين', 'Online'),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.brandBlue,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  if (body.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(Icons.schedule_rounded,
                          size: 14, color: Color(0xFF8A93A8)),
                      const SizedBox(width: 5),
                      Text(
                        _when(context),
                        style: const TextStyle(
                            fontSize: 11.5, color: Color(0xFF8A93A8)),
                      ),
                      if (location.isNotEmpty) ...[
                        const SizedBox(width: 12),
                        const Icon(Icons.place_outlined,
                            size: 14, color: Color(0xFF8A93A8)),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 11.5, color: Color(0xFF8A93A8)),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
