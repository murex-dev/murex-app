import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/supabase_client.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/loading_skeleton.dart';

/// Bilingual copy that does not live in the shared localizations file yet.
String _t(BuildContext context, String ar, String en) =>
    AppLocalizations.of(context).isArabic ? ar : en;

/// Developer Timeline (spec §14): the user's own technical journey.
///
/// Reads and writes `timeline_events` (owner only for writes; visibility is a
/// per-event flag enforced by RLS). Delete is soft: `deleted_at` is set, which
/// hides the row from everyone else while the owner keeps their history.
class TimelineScreen extends StatefulWidget {
  const TimelineScreen({super.key});

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineEvent {
  const _TimelineEvent({
    required this.id,
    required this.kind,
    required this.title,
    required this.description,
    required this.eventDate,
    required this.isPublic,
  });

  final String id;
  final String kind;
  final String title;
  final String description;
  final DateTime? eventDate;
  final bool isPublic;

  static _TimelineEvent fromRow(Map<String, dynamic> row) {
    return _TimelineEvent(
      id: row['id'].toString(),
      kind: (row['kind'] ?? 'custom').toString(),
      title: (row['title'] ?? '').toString(),
      description: (row['description'] ?? '').toString(),
      eventDate: DateTime.tryParse('${row['event_date']}'),
      isPublic: row['is_public'] != false,
    );
  }
}

const List<String> _kinds = <String>[
  'first_line_of_code',
  'first_project',
  'first_published_project',
  'first_team',
  'first_challenge',
  'new_skill',
  'project_completed',
  'learning_milestone',
  'custom',
];

IconData _iconForKind(String kind) {
  switch (kind) {
    case 'first_line_of_code':
      return Icons.code;
    case 'first_project':
      return Icons.folder_outlined;
    case 'first_published_project':
      return Icons.rocket_launch_outlined;
    case 'first_team':
      return Icons.groups_outlined;
    case 'first_challenge':
      return Icons.flag_outlined;
    case 'new_skill':
      return Icons.psychology_outlined;
    case 'project_completed':
      return Icons.check_circle_outline;
    case 'learning_milestone':
      return Icons.school_outlined;
    default:
      return Icons.timeline;
  }
}

String _labelForKind(BuildContext context, String kind) {
  switch (kind) {
    case 'first_line_of_code':
      return _t(context, 'أول سطر كود', 'First line of code');
    case 'first_project':
      return _t(context, 'أول مشروع', 'First project');
    case 'first_published_project':
      return _t(context, 'أول مشروع منشور', 'First published project');
    case 'first_team':
      return _t(context, 'أول فريق', 'First team');
    case 'first_challenge':
      return _t(context, 'أول تحدٍ', 'First challenge');
    case 'new_skill':
      return _t(context, 'مهارة جديدة', 'New skill');
    case 'project_completed':
      return _t(context, 'مشروع مكتمل', 'Project completed');
    case 'learning_milestone':
      return _t(context, 'محطة تعلّم', 'Learning milestone');
    default:
      return _t(context, 'حدث', 'Event');
  }
}

class _TimelineScreenState extends State<TimelineScreen> {
  Future<List<_TimelineEvent>>? _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<List<_TimelineEvent>> _load() async {
    final userId = AuthService().currentUser?.id;
    if (userId == null) return const [];
    final rows = await SupabaseService.client
        .from('timeline_events')
        .select()
        .eq('user_id', userId)
        .filter('deleted_at', 'is', null)
        .order('event_date', ascending: false);
    return (rows as List)
        .map((row) => _TimelineEvent.fromRow(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<void> _addEvent() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _AddEventSheet(),
    );
    if (created == true) _reload();
  }

  Future<void> _setVisibility(_TimelineEvent event, bool isPublic) async {
    try {
      await SupabaseService.client
          .from('timeline_events')
          .update({'is_public': isPublic})
          .eq('id', event.id);
      _reload();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _t(context, 'تعذر تحديث الظهور', 'Could not update visibility'),
            ),
          ),
        );
      }
    }
  }

  Future<void> _deleteEvent(_TimelineEvent event) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_t(context, 'حذف الحدث', 'Delete event')),
        content: Text(
          _t(
            context,
            'سيختفي الحدث من الخط الزمني للآخرين.',
            'The event disappears from your public timeline.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(AppLocalizations.of(context).cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(_t(context, 'حذف', 'Delete')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await SupabaseService.client
          .from('timeline_events')
          .update({'deleted_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', event.id);
      _reload();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_t(context, 'تعذر الحذف', 'Could not delete')),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.myTimeline)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addEvent,
        icon: const Icon(Icons.add),
        label: Text(_t(context, 'إضافة حدث', 'Add event')),
      ),
      body: FutureBuilder<List<_TimelineEvent>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingSkeleton();
          }
          if (snapshot.hasError) {
            return EmptyState(
              icon: Icons.cloud_off_outlined,
              title: _t(context, 'تعذر تحميل الخط الزمني', 'Could not load the timeline'),
              subtitle: l10n.retry,
            );
          }
          final events = snapshot.data ?? const <_TimelineEvent>[];
          if (events.isEmpty) {
            return EmptyState(
              icon: Icons.timeline,
              title: _t(context, 'خطك الزمني فاضي', 'Your timeline is empty'),
              subtitle: _t(
                context,
                'أضف أول محطة: أول سطر كود، أول مشروع، أو مهارة جديدة.',
                'Add your first milestone: first line of code, first project, or a new skill.',
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              itemCount: events.length,
              itemBuilder: (context, index) {
                final event = events[index];
                return _TimelineTile(
                  event: event,
                  isLast: index == events.length - 1,
                  onToggleVisibility: () => _setVisibility(event, !event.isPublic),
                  onDelete: () => _deleteEvent(event),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _TimelineTile extends StatelessWidget {
  const _TimelineTile({
    required this.event,
    required this.isLast,
    required this.onToggleVisibility,
    required this.onDelete,
  });

  final _TimelineEvent event;
  final bool isLast;
  final VoidCallback onToggleVisibility;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = event.eventDate;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: theme.colorScheme.primaryContainer,
                child: Icon(
                  _iconForKind(event.kind),
                  size: 18,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: theme.colorScheme.outlineVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          event.title,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'visibility') onToggleVisibility();
                          if (value == 'delete') onDelete();
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'visibility',
                            child: Text(
                              event.isPublic
                                  ? _t(context, 'اجعله خاصًا', 'Make private')
                                  : _t(context, 'اجعله عامًا', 'Make public'),
                            ),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text(_t(context, 'حذف', 'Delete')),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Text(
                    '${_labelForKind(context, event.kind)}'
                    '${date == null ? '' : ' • ${date.year}/${date.month}/${date.day}'}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (event.description.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(event.description),
                  ],
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        event.isPublic ? Icons.public : Icons.lock_outline,
                        size: 14,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        event.isPublic
                            ? _t(context, 'عام', 'Public')
                            : _t(context, 'خاص', 'Private'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddEventSheet extends StatefulWidget {
  const _AddEventSheet();

  @override
  State<_AddEventSheet> createState() => _AddEventSheetState();
}

class _AddEventSheetState extends State<_AddEventSheet> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _description = TextEditingController();
  String _kind = 'custom';
  DateTime _date = DateTime.now();
  bool _isPublic = true;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final userId = AuthService().currentUser?.id;
    final title = _title.text.trim();
    if (userId == null || title.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      await SupabaseService.client.from('timeline_events').insert({
        'user_id': userId,
        'kind': _kind,
        'title': title,
        'description': _description.text.trim().isEmpty
            ? null
            : _description.text.trim(),
        'event_date': _date.toIso8601String().split('T').first,
        'is_public': _isPublic,
      });
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _t(context, 'تعذر حفظ الحدث', 'Could not save the event'),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _t(context, 'حدث جديد', 'New event'),
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _title,
            maxLength: 120,
            decoration: InputDecoration(
              labelText: _t(context, 'العنوان', 'Title'),
            ),
          ),
          TextField(
            controller: _description,
            maxLength: 1000,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: _t(context, 'الوصف (اختياري)', 'Description (optional)'),
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _kind,
            decoration: InputDecoration(
              labelText: _t(context, 'النوع', 'Type'),
            ),
            items: _kinds
                .map(
                  (kind) => DropdownMenuItem(
                    value: kind,
                    child: Text(_labelForKind(context, kind)),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) setState(() => _kind = value);
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.event_outlined),
                  label: Text('${_date.year}/${_date.month}/${_date.day}'),
                ),
              ),
              const SizedBox(width: 12),
              Switch(
                value: _isPublic,
                onChanged: (value) => setState(() => _isPublic = value),
              ),
              Text(_t(context, 'عام', 'Public')),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(
                _saving
                    ? _t(context, 'جاري الحفظ...', 'Saving...')
                    : _t(context, 'حفظ', 'Save'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
