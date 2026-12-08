import 'dart:io';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/auth_service.dart';
import '../../core/utils/storage_urls.dart';
import '../../core/services/supabase_client.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/message_bubble.dart';
import '../../core/errors/failure_text.dart';

/// One conversation (spec §18): messages oldest first, own messages on the
/// right. Live over Supabase Realtime, with replies, reactions, a typing
/// indicator and presence.
class ConversationScreen extends ConsumerStatefulWidget {
  const ConversationScreen({super.key, required this.conversationId});

  final String conversationId;

  @override
  ConsumerState<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends ConsumerState<ConversationScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();

  List<Map<String, dynamic>> _messages = [];
  final Map<String, Map<String, dynamic>> _replyTargets = {};
  final Map<String, Map<String, String>> _reactionsByMessage = {};
  Map<String, dynamic>? _replyTo;
  bool _loading = true;
  bool _sending = false;
  int _othersOnline = 0;
  bool _otherTyping = false;
  String _myId = '';

  // the other person in this conversation, for the header: who you are talking
  // to, and a way to reach them or block them without leaving the chat
  String _otherId = '';
  String _otherName = '';
  String _otherHandle = '';
  String _otherAvatar = '';
  bool _isBlocked = false;
  bool _blockBusy = false;
  DateTime? _otherLastRead;

  // who they are as a professional, which is what this room is about
  String _otherSpecialty = '';
  int? _otherYears;
  List<String> _otherSkills = const [];
  int? _otherProjects;

  RealtimeChannel? _channel;
  Timer? _typingStop;
  Timer? _typingClear;
  Timer? _reloadDebounce;
  DateTime _lastTypingSent = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _myId = AuthService().currentUser?.id ?? '';
    _messageController.addListener(_onTyping);
    _load();
    _loadHeader();
    _subscribe();
    _markRead();
  }

  @override
  void dispose() {
    _typingStop?.cancel();
    _typingClear?.cancel();
    _reloadDebounce?.cancel();
    _messageController.removeListener(_onTyping);
    _messageController.dispose();
    _scrollController.dispose();
    final channel = _channel;
    if (channel != null) {
      SupabaseService.client.removeChannel(channel);
    }
    super.dispose();
  }

  void _scheduleReload() {
    _reloadDebounce?.cancel();
    _reloadDebounce = Timer(const Duration(milliseconds: 250), _load);
  }

  Future<void> _subscribe() async {
    final channel = SupabaseService.client.channel(
      'conversation:${widget.conversationId}',
    );
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'conversation_id',
            value: widget.conversationId,
          ),
          callback: (_) => _scheduleReload(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'conversation_id',
            value: widget.conversationId,
          ),
          callback: (_) => _scheduleReload(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'message_reactions',
          callback: (_) => _scheduleReload(),
        )
        .onBroadcast(
          event: 'typing',
          callback: (payload) {
            final from = payload['user_id']?.toString();
            if (from == null || from == _myId) return;
            if (!mounted) return;
            setState(() => _otherTyping = true);
            _typingClear?.cancel();
            _typingClear = Timer(const Duration(seconds: 4), () {
              if (mounted) setState(() => _otherTyping = false);
            });
          },
        )
        .onPresenceSync((_) {
      var others = 0;
      for (final single in channel.presenceState()) {
        for (final presence in single.presences) {
          if (presence.payload['user_id']?.toString() != _myId) others++;
        }
      }
      if (!mounted) return;
      setState(() => _othersOnline = others);
    });
    _channel = channel;
    channel.subscribe((status, error) async {
      if (status == RealtimeSubscribeStatus.subscribed && _myId.isNotEmpty) {
        await channel.track({'user_id': _myId});
      }
    });
  }

  void _onTyping() {
    if (_myId.isEmpty) return;
    final now = DateTime.now();
    if (now.difference(_lastTypingSent) < const Duration(seconds: 2)) return;
    _lastTypingSent = now;
    _channel?.sendBroadcastMessage(
      event: 'typing',
      payload: {'user_id': _myId},
    );
    _typingStop?.cancel();
  }

  /// Who the header is about: the member who is not me, with the name and
  /// avatar the rest of the app already shows for them.
  Future<void> _loadHeader() async {
    if (_myId.isEmpty) return;
    try {
      final row = await SupabaseService.client
          .from('conversations')
          .select('*, conversation_members(user_id, last_read_at, '
              'profiles!conversation_members_user_id_fkey('
              'display_name, username, avatar_path, specialty, '
              'years_experience, skills))')
          .eq('id', widget.conversationId)
          .maybeSingle();
      final members = (row?['conversation_members'] as List?) ?? const [];
      Map<String, dynamic>? other;
      for (final member in members) {
        final map = Map<String, dynamic>.from(member as Map);
        if (map['user_id']?.toString() != _myId) {
          other = map;
          break;
        }
      }
      final person = other?['profiles'] is Map
          ? Map<String, dynamic>.from(other!['profiles'] as Map)
          : const <String, dynamic>{};
      if (!mounted) return;
      setState(() {
        _otherId = other?['user_id']?.toString() ?? '';
        _otherLastRead =
            DateTime.tryParse((other?['last_read_at'] as String?) ?? '')
                ?.toUtc();
        _otherHandle = (person['username'] as String?)?.trim() ?? '';
        final display = (person['display_name'] as String?)?.trim() ?? '';
        _otherName = display.isNotEmpty ? display : _otherHandle;
        _otherAvatar =
            avatarPublicUrl(person['avatar_path'] as String?)?.trim() ?? '';
        _otherSpecialty = (person['specialty'] as String?)?.trim() ?? '';
        _otherYears = person['years_experience'] is int
            ? person['years_experience'] as int
            : int.tryParse('${person['years_experience'] ?? ''}');
        _otherSkills = (person['skills'] as List?)
                ?.map((skill) => skill.toString().trim())
                .where((skill) => skill.isNotEmpty)
                .take(3)
                .toList() ??
            const [];
      });
      await _loadBlockState();
      await _loadProjectCount();
    } catch (_) {
      // a missing header is not a reason to lose the messages
    }
  }

  /// Proof of work, not a number out of the air: how many projects this person
  /// has on their profile.
  Future<void> _loadProjectCount() async {
    if (_otherId.isEmpty) return;
    try {
      final rows = await SupabaseService.client
          .from('projects')
          .select('id')
          .eq('owner_id', _otherId)
          .filter('deleted_at', 'is', null);
      if (!mounted) return;
      setState(() => _otherProjects = (rows as List).length);
    } catch (_) {}
  }

  Future<void> _loadBlockState() async {
    if (_otherId.isEmpty) return;
    try {
      final rows = await SupabaseService.client
          .from('blocks')
          .select('blocked_id')
          .eq('blocker_id', _myId)
          .eq('blocked_id', _otherId)
          .limit(1);
      if (!mounted) return;
      setState(() => _isBlocked = (rows as List).isNotEmpty);
    } catch (_) {}
  }

  Future<void> _toggleBlock() async {
    if (_otherId.isEmpty || _blockBusy) return;
    setState(() => _blockBusy = true);
    final wasBlocked = _isBlocked;
    try {
      if (wasBlocked) {
        await SupabaseService.client
            .from('blocks')
            .delete()
            .eq('blocker_id', _myId)
            .eq('blocked_id', _otherId);
      } else {
        await SupabaseService.client.from('blocks').insert({
          'blocker_id': _myId,
          'blocked_id': _otherId,
        });
      }
      if (!mounted) return;
      setState(() => _isBlocked = !wasBlocked);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            wasBlocked
                ? AppLocalizations.of(context).t('unblocked')
                : AppLocalizations.of(context).t('blocked'),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failureText(context, e))),
      );
    } finally {
      if (mounted) setState(() => _blockBusy = false);
    }
  }

  /// Deleting your own message leaves the row and its place in the thread, so
  /// the other side sees that something was removed rather than a gap.
  Future<void> _deleteMessage(Map<String, dynamic> message) async {
    try {
      await SupabaseService.client.from('messages').update({
        'deleted_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', message['id']);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failureText(context, e))),
      );
    }
  }

  Future<void> _markRead() async {
    if (_myId.isEmpty) return;
    try {
      await SupabaseService.client
          .from('conversation_members')
          .update({'last_read_at': DateTime.now().toUtc().toIso8601String()})
          .eq('conversation_id', widget.conversationId)
          .eq('user_id', _myId);
    } catch (_) {
      // Read state is a nicety; the conversation still works without it.
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    try {
      final rows = await SupabaseService.client
          .from('messages')
          .select()
          .eq('conversation_id', widget.conversationId)
          .order('created_at', ascending: true);
      final messages = (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();

      // chat images live in a private bucket: resolve a short-lived URL once
      // here so the bubble can just render it
      for (final message in messages) {
        final path = (message['image_path'] as String?)?.trim() ?? '';
        if (path.isEmpty) continue;
        final signed = await signedStorageUrl(AppConstants.chatBucket, path);
        if (signed != null) message['image_url'] = signed;
      }

      final ids =
          messages.map((m) => m['id']?.toString()).whereType<String>().toList();

      final replyIds = messages
          .map((m) => m['reply_to_id']?.toString())
          .whereType<String>()
          .toSet()
          .toList();

      final targets = <String, Map<String, dynamic>>{};
      if (replyIds.isNotEmpty) {
        final replies = await SupabaseService.client
            .from('messages')
            .select('id, body, sender_id, deleted_at')
            .inFilter('id', replyIds);
        for (final row in replies as List) {
          final map = Map<String, dynamic>.from(row as Map);
          targets[map['id'].toString()] = map;
        }
      }

      final reactions = <String, Map<String, String>>{};
      if (ids.isNotEmpty) {
        final rows = await SupabaseService.client
            .from('message_reactions')
            .select('message_id, user_id, reaction')
            .inFilter('message_id', ids);
        for (final row in rows as List) {
          final map = Map<String, dynamic>.from(row as Map);
          final messageId = map['message_id'].toString();
          reactions.putIfAbsent(
                  messageId, () => {})[map['user_id'].toString()] =
              map['reaction'].toString();
        }
      }

      if (!mounted) return;
      setState(() {
        _messages = messages;
        _replyTargets
          ..clear()
          ..addAll(targets);
        _reactionsByMessage
          ..clear()
          ..addAll(reactions);
        _loading = false;
      });
      _scrollToEnd();
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    });
  }

  String _formatTime(dynamic raw) {
    if (raw is! String) return '';
    final date = DateTime.tryParse(raw)?.toLocal();
    if (date == null) return '';
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String _dayLabel(BuildContext context, DateTime day) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final that = DateTime(day.year, day.month, day.day);
    final diff = today.difference(that).inDays;
    if (diff == 0) return l10n.t('today');
    if (diff == 1) return l10n.t('yesterday');
    return '${day.day}/${day.month}/${day.year}';
  }

  /// Picks an image, uploads it to the private `chat` bucket under the
  /// sender's folder (the schema requires that prefix) and sends a message
  /// that carries the path. A missing bucket is reported, never swallowed.
  Future<void> _pickAndSendImage() async {
    if (_myId.isEmpty || _sending) return;
    final l10n = AppLocalizations.of(context);
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: AppConstants.imageQuality,
      maxWidth: 1600,
    );
    if (picked == null) return;
    setState(() => _sending = true);
    try {
      final path = '$_myId/${DateTime.now().millisecondsSinceEpoch}.jpg';
      await SupabaseService.client.storage
          .from(AppConstants.chatBucket)
          .upload(path, File(picked.path));
      await SupabaseService.client.from('messages').insert({
        'conversation_id': widget.conversationId,
        'sender_id': _myId,
        'image_path': path,
      });
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.t('imageSendFailed'))),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _send() async {
    final body = _messageController.text.trim();
    if (body.isEmpty || _myId.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await SupabaseService.client.from('messages').insert({
        'conversation_id': widget.conversationId,
        'sender_id': _myId,
        'body': body,
        if (_replyTo != null) 'reply_to_id': _replyTo!['id'],
      });
      _messageController.clear();
      if (mounted) setState(() => _replyTo = null);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failureText(context, e))),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _toggleReaction(String messageId, String reaction) async {
    if (_myId.isEmpty) return;
    final mine = _reactionsByMessage[messageId]?[_myId];
    try {
      await SupabaseService.client
          .from('message_reactions')
          .delete()
          .eq('message_id', messageId)
          .eq('user_id', _myId);
      if (mine != reaction) {
        await SupabaseService.client.from('message_reactions').insert({
          'message_id': messageId,
          'user_id': _myId,
          'reaction': reaction,
        });
      }
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failureText(context, e))),
      );
    }
  }

  void _openMessageActions(Map<String, dynamic> message) {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: MessageBubble.reactionIcons.entries.map((entry) {
                    return IconButton(
                      iconSize: 28,
                      tooltip: entry.key,
                      icon: Icon(entry.value),
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        _toggleReaction(message['id'].toString(), entry.key);
                      },
                    );
                  }).toList(),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.reply_outlined),
                title: Text(l10n.t('reply')),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  setState(() => _replyTo = message);
                },
              ),
              if (message['sender_id']?.toString() == _myId &&
                  message['deleted_at'] == null)
                ListTile(
                  leading: const Icon(Icons.delete_outline),
                  title: Text(l10n.t('delete')),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _deleteMessage(message);
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  /// The other side's read mark comes from their own last_read_at, which the
  /// screen refreshes whenever the conversation reloads.
  bool _readByOther(Object? createdAt) {
    final read = _otherLastRead;
    if (read == null) return false;
    final sent = DateTime.tryParse((createdAt as String?) ?? '');
    if (sent == null) return false;
    return !sent.toUtc().isAfter(read);
  }

  String _t(String arabic, String english) =>
      Localizations.localeOf(context).languageCode == 'ar' ? arabic : english;

  String _craftLabel() {
    final specialty = switch (_otherSpecialty) {
      'developer' => _t('مبرمج', 'Developer'),
      'designer' => _t('مصمم', 'Designer'),
      'marketing' => _t('تسويق', 'Marketing'),
      'content' => _t('محتوى', 'Content'),
      _ => '',
    };
    final parts = <String>[
      if (specialty.isNotEmpty) specialty,
      if (_otherYears != null && _otherYears! > 0)
        _t('$_otherYears سنين خبرة', '${_otherYears}y experience'),
      if (_otherProjects != null && _otherProjects! > 0)
        _t('$_otherProjects مشروع', '$_otherProjects projects'),
      if (_otherSkills.isNotEmpty) _otherSkills.first,
    ];
    return parts.join(' · ');
  }

  /// One compact line about the person, and the one move this room exists for:
  /// turning the talk into a request. It stays one row tall so the conversation
  /// keeps the screen.
  Widget _proStrip(ThemeData theme, AppLocalizations l10n) {
    final craft = _craftLabel();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.lightTintBorder),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                craft.isEmpty ? _t('عضو في MuRex', 'On MuRex') : craft,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 34,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.lightAccent,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: _otherId.isEmpty ? null : _openRequestSheet,
                icon: const Icon(Icons.assignment_outlined, size: 16),
                label: Text(
                  _t('اطلب شغل', 'Request work'),
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// A request is a message with a shape: the title, the detail and what it
  /// pays, written into the thread so both sides keep it in one place.
  Future<void> _openRequestSheet() async {
    final titleController = TextEditingController();
    final detailController = TextEditingController();
    final budgetController = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 4,
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _t('طلب شغل', 'Work request'),
                style: Theme.of(sheetContext)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleController,
                decoration: InputDecoration(
                  labelText: _t('المطلوب', 'What you need'),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: detailController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: _t('تفاصيل', 'Details'),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: budgetController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _t('الميزانية (اختياري)', 'Budget (optional)'),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.lightAccent,
                    minimumSize: const Size.fromHeight(46),
                  ),
                  onPressed: () {
                    final title = titleController.text.trim();
                    if (title.isEmpty) return;
                    Navigator.of(sheetContext).pop();
                    _sendRequest(
                      title: title,
                      detail: detailController.text.trim(),
                      budget: budgetController.text.trim(),
                    );
                  },
                  child: Text(_t('ابعت الطلب', 'Send the request')),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _sendRequest({
    required String title,
    required String detail,
    required String budget,
  }) async {
    if (_myId.isEmpty || _sending) return;
    setState(() => _sending = true);
    final body = StringBuffer()
      ..writeln('📋 ${_t('طلب شغل', 'Work request')}: $title')
      ..writeln()
      ..writeln(detail)
      ..writeln()
      ..write(
          budget.isEmpty ? '' : _t('الميزانية: $budget', 'Budget: $budget'));
    try {
      await SupabaseService.client.from('messages').insert({
        'conversation_id': widget.conversationId,
        'sender_id': _myId,
        'body': body.toString().trim(),
      });
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failureText(context, e))),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _headerAvatar(ThemeData theme) {
    // A person with no photo gets the default silhouette, not their initial:
    // a letter is not a face, and it was the first thing he noticed.
    return CircleAvatar(
      radius: 17,
      backgroundColor: theme.colorScheme.surfaceContainerHighest,
      backgroundImage: _otherAvatar.isNotEmpty
          ? CachedNetworkImageProvider(_otherAvatar)
          : null,
      child: _otherAvatar.isEmpty
          ? Icon(
              Icons.person_rounded,
              size: 19,
              color: theme.colorScheme.onSurfaceVariant,
            )
          : null,
    );
  }

  Widget _dateChip(BuildContext context, DateTime day) {
    final theme = Theme.of(context);
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 12),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          _dayLabel(context, day),
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _bubble(
    BuildContext context,
    Map<String, dynamic> message,
    bool isMine,
  ) {
    final l10n = AppLocalizations.of(context);
    final deleted = message['deleted_at'] != null;
    final replyId = message['reply_to_id']?.toString();
    final target = replyId == null ? null : _replyTargets[replyId];
    final mine = _reactionsByMessage[message['id'].toString()] ?? const {};
    final counts = <String, int>{};
    for (final value in mine.values) {
      counts[value] = (counts[value] ?? 0) + 1;
    }
    return MessageBubble(
      body: deleted
          ? l10n.t('messageDeleted')
          : (message['body'] as String?) ?? '',
      time: _formatTime(message['created_at']),
      isMine: isMine,
      read: isMine && _readByOther(message['created_at']),
      deleted: deleted,
      imageUrl: message['image_url'] as String?,
      replyPreview: target == null
          ? null
          : (target['deleted_at'] != null
              ? l10n.t('messageDeleted')
              : ((target['body'] as String?) ?? '').split('\n').first),
      reactions: counts,
      onLongPress: () => _openMessageActions(message),
      onReactionTap: (reaction) =>
          _toggleReaction(message['id'].toString(), reaction),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    final isDark = theme.brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? AppColors.darkTint : AppColors.lightTint,
      // The header says who you are talking to and opens them: a chat with no
      // name and no way through to the person is a chat you cannot leave.
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.darkTint : AppColors.lightTint,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/messages');
            }
          },
        ),
        titleSpacing: 0,
        title: InkWell(
          onTap: _otherId.isEmpty
              ? null
              : () => context.push(
                  '/chat-person/$_otherId?conversation=${widget.conversationId}'),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Row(
              children: [
                _headerAvatar(theme),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _otherName.isEmpty ? l10n.messages : _otherName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          textDirection: TextDirection.ltr,
                          _otherTyping
                              ? l10n.t('typingNow')
                              : (_othersOnline > 0
                                  ? l10n.t('onlineNow')
                                  : (_otherHandle.isEmpty
                                      ? ''
                                      : '@$_otherHandle')),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          if (_otherId.isNotEmpty)
            PopupMenuButton<String>(
              tooltip: l10n.t('block'),
              onSelected: (value) {
                if (value == 'block') _toggleBlock();
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'block',
                  child: Row(
                    children: [
                      Icon(
                        _isBlocked
                            ? Icons.lock_open_rounded
                            : Icons.block_rounded,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Text(_isBlocked ? l10n.t('unblock') : l10n.t('block')),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
      body: Column(
        children: [
          _proStrip(theme, l10n),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                    ? EmptyState(
                        icon: Icons.chat_bubble_outline,
                        title: l10n.t('noMessagesYet'),
                        subtitle: l10n.t('noMessagesYetDesc'),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final message = _messages[index];
                          final isMine =
                              message['sender_id']?.toString() == _myId;
                          final created = DateTime.tryParse(
                                  message['created_at']?.toString() ?? '')
                              ?.toLocal();
                          var showDate = index == 0;
                          if (!showDate && created != null) {
                            final previous = DateTime.tryParse(
                              _messages[index - 1]['created_at']?.toString() ??
                                  '',
                            )?.toLocal();
                            showDate = previous == null ||
                                previous.year != created.year ||
                                previous.month != created.month ||
                                previous.day != created.day;
                          }
                          final bubble = _bubble(context, message, isMine);
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (showDate && created != null)
                                _dateChip(context, created),
                              bubble,
                            ],
                          );
                        },
                      ),
          ),
          if (_replyTo != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
              child: Row(
                children: [
                  Icon(
                    Icons.reply_outlined,
                    size: 16,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${l10n.t('replyingTo')}: '
                      '${((_replyTo!['body'] as String?) ?? '').split('\n').first}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.t('cancel'),
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(() => _replyTo = null),
                  ),
                ],
              ),
            ),
          SafeArea(
            top: false,
            // immersive mode takes the system bar away, so the composer keeps
            // its own floor: without it the send button sat on the screen edge
            minimum: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: theme.dividerColor)),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: l10n.t('attachImage'),
                    onPressed: _sending ? null : _pickAndSendImage,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    color: AppColors.brandBlue,
                  ),
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      minLines: 1,
                      maxLines: 5,
                      decoration: InputDecoration(
                        hintText: l10n.t('typeMessage'),
                        isDense: true,
                        filled: true,
                        fillColor: theme.colorScheme.surfaceContainerHighest,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide:
                              BorderSide(color: theme.colorScheme.outline),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide:
                              BorderSide(color: theme.colorScheme.outline),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(
                              color: AppColors.brandBlue, width: 1.4),
                        ),
                      ),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 42,
                    height: 42,
                    child: Material(
                      color: AppColors.lightAccent,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _sending ? null : _send,
                        child: Center(
                          child: _sending
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : Transform.flip(
                                  // the paper plane points the way the text
                                  // runs, so it reads as send in both directions
                                  flipX: Directionality.of(context) ==
                                      TextDirection.rtl,
                                  child: const Icon(Icons.send_rounded,
                                      size: 19, color: Colors.white),
                                ),
                        ),
                      ),
                    ),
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
