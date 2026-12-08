import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/auth_service.dart';
import '../../core/services/supabase_client.dart';
import '../../core/localization/app_localizations.dart';
import '../../shared/widgets/empty_state.dart';

/// One conversation (spec §18): messages oldest first, own messages on the
/// right. Live over Supabase Realtime, with replies, reactions, a typing
/// indicator and presence.
class ConversationScreen extends ConsumerStatefulWidget {
  const ConversationScreen({super.key, required this.conversationId});

  final String conversationId;

  @override
  ConsumerState<ConversationScreen> createState() =>
      _ConversationScreenState();
}

class _ConversationScreenState extends ConsumerState<ConversationScreen> {
  static const _reactions = <String, IconData>{
    'like': Icons.thumb_up_alt_outlined,
    'love': Icons.favorite_border,
    'laugh': Icons.sentiment_very_satisfied_outlined,
    'wow': Icons.mood_outlined,
    'sad': Icons.sentiment_dissatisfied_outlined,
    'angry': Icons.sentiment_very_dissatisfied_outlined,
  };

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
          final state = channel.presenceState();
          var others = 0;
          for (final entries in state.values) {
            for (final entry in entries) {
              if (entry['user_id']?.toString() != _myId) others++;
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

      final ids = messages
          .map((m) => m['id']?.toString())
          .whereType<String>()
          .toList();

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
          reactions.putIfAbsent(messageId, () => {})[map['user_id'].toString()] =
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
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).t('backendNotReady')),
          ),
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
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).t('backendNotReady')),
        ),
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
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: _reactions.entries.map((entry) {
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
            ],
          ),
        );
      },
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

  Widget _bubble(BuildContext context, Map<String, dynamic> message, bool isMine) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final deleted = message['deleted_at'] != null;
    final body = deleted
        ? l10n.t('messageDeleted')
        : (message['body'] as String?) ?? '';
    final time = _formatTime(message['created_at']);
    final replyId = message['reply_to_id']?.toString();
    final target = replyId == null ? null : _replyTargets[replyId];
    final reactions = _reactionsByMessage[message['id'].toString()] ?? {};

    final counts = <String, int>{};
    for (final value in reactions.values) {
      counts[value] = (counts[value] ?? 0) + 1;
    }

    return Column(
      crossAxisAlignment:
          isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.75,
          ),
          decoration: BoxDecoration(
            color: isMine
                ? theme.colorScheme.primary
                : theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(isMine ? 18 : 4),
              bottomRight: Radius.circular(isMine ? 4 : 18),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (target != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: isMine
                        ? Colors.black.withValues(alpha: 0.15)
                        : theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    (target['deleted_at'] != null
                            ? l10n.t('messageDeleted')
                            : (target['body'] as String?) ?? '')
                        .split('\n')
                        .first,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: isMine
                          ? Colors.white70
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              Text(
                body,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: isMine
                      ? Colors.white
                      : theme.colorScheme.onSurface,
                  fontStyle: deleted ? FontStyle.italic : FontStyle.normal,
                ),
              ),
              if (time.isNotEmpty) ...[
                const SizedBox(height: 2),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    time,
                    style: TextStyle(
                      fontSize: 11,
                      color: isMine
                          ? Colors.white70
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (counts.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 6, left: 4, right: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: counts.entries.map((entry) {
                final icon = _reactions[entry.key] ?? Icons.circle_outlined;
                return Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () =>
                        _toggleReaction(message['id'].toString(), entry.key),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.messages),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(16),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 16, bottom: 4),
              child: Text(
                _otherTyping
                    ? l10n.t('typingNow')
                    : (_othersOnline > 0 ? l10n.t('onlineNow') : ''),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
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
                          final created =
                              DateTime.tryParse(message['created_at']?.toString() ?? '')
                                  ?.toLocal();
                          var showDate = index == 0;
                          if (!showDate && created != null) {
                            final previous = DateTime.tryParse(
                              _messages[index - 1]['created_at']?.toString() ?? '',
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
                              GestureDetector(
                                onLongPress: () => _openMessageActions(message),
                                child: Align(
                                  alignment: isMine
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: bubble,
                                ),
                              ),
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
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: theme.dividerColor)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      minLines: 1,
                      maxLines: 5,
                      decoration: InputDecoration(
                        hintText: l10n.t('typeMessage'),
                      ),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    icon: _sending
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
                    onPressed: _sending ? null : _send,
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
