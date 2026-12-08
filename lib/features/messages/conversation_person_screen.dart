import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/errors/failure_text.dart';
import '../../core/services/profile_media.dart';
import '../../core/services/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/storage_urls.dart';

/// The person behind a conversation, as a page rather than a header: who they
/// are as a professional, how to reach them, and the controls a person expects
/// in a chat. Reached by tapping the avatar or the name in the thread.
class ConversationPersonScreen extends ConsumerStatefulWidget {
  const ConversationPersonScreen({
    super.key,
    required this.userId,
    required this.conversationId,
  });

  final String userId;
  final String conversationId;

  @override
  ConsumerState<ConversationPersonScreen> createState() =>
      _ConversationPersonScreenState();
}

class _ConversationPersonScreenState
    extends ConsumerState<ConversationPersonScreen> {
  Map<String, dynamic> _person = const {};
  List<Map<String, dynamic>> _projects = const [];
  String _avatarUrl = '';
  String _phone = '';
  bool _phoneVisible = false;
  bool _blocked = false;
  bool _busy = false;
  bool _savingCover = false;
  bool _loading = true;
  Object? _error;

  String _t(String arabic, String english) =>
      Localizations.localeOf(context).languageCode == 'ar' ? arabic : english;

  String get _myId => SupabaseService.client.auth.currentUser?.id ?? '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final profile = await SupabaseService.client
          .from('profiles')
          .select()
          .eq('id', widget.userId)
          .maybeSingle();
      _person = profile ?? const {};
      _avatarUrl =
          avatarPublicUrl(_person['avatar_path'] as String?)?.trim() ?? '';

      try {
        final projects = await SupabaseService.client
            .from('projects')
            .select('id, name, technologies, status')
            .eq('owner_id', widget.userId)
            .filter('deleted_at', 'is', null)
            .order('created_at', ascending: false)
            .limit(3);
        _projects = (projects as List).cast<Map<String, dynamic>>();
      } catch (_) {}

      // The number is only readable when its owner chose to show it; a row that
      // does not come back simply means they kept it private.
      try {
        final phone = await SupabaseService.client
            .from('profile_phones')
            .select('phone, visible')
            .eq('user_id', widget.userId)
            .maybeSingle();
        if (phone != null) {
          _phone = (phone['phone'] as String?)?.trim() ?? '';
          _phoneVisible = phone['visible'] == true;
        }
      } catch (_) {}

      try {
        final block = await SupabaseService.client
            .from('blocks')
            .select('blocked_id')
            .eq('blocker_id', _myId)
            .eq('blocked_id', widget.userId)
            .limit(1);
        _blocked = (block as List).isNotEmpty;
      } catch (_) {}

      if (!mounted) return;
      setState(() => _loading = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  Future<void> _pickCover() async {
    if (_savingCover) return;
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (picked == null) return;
    if (!mounted) return;
    setState(() => _savingCover = true);
    try {
      final path =
          await ProfileMedia.uploadCover(widget.userId, File(picked.path));
      await SupabaseService.client
          .from('profiles')
          .update({'cover_path': path}).eq('id', widget.userId);
      if (!mounted) return;
      setState(() {
        _person = {..._person, 'cover_path': path};
        _savingCover = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_t('اتغير الغلاف', 'Cover updated'))),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _savingCover = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failureText(context, error))),
      );
    }
  }

  Future<void> _toggleBlock() async {
    if (_busy) return;
    setState(() => _busy = true);
    final wasBlocked = _blocked;
    try {
      if (wasBlocked) {
        await SupabaseService.client
            .from('blocks')
            .delete()
            .eq('blocker_id', _myId)
            .eq('blocked_id', widget.userId);
      } else {
        await SupabaseService.client.from('blocks').insert({
          'blocker_id': _myId,
          'blocked_id': widget.userId,
        });
      }
      if (!mounted) return;
      setState(() => _blocked = !wasBlocked);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(wasBlocked
              ? _t('اتلغى الحظر', 'Unblocked')
              : _t('اتحظر', 'Blocked')),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failureText(context, error))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteConversation() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_t('حذف المحادثة', 'Delete conversation')),
        content: Text(_t(
          'المحادثة هتتشال من عندك انت بس، ومش هتتشال من عنده.',
          'It disappears for you only; they keep their copy.',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(_t('إلغاء', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(_t('احذف', 'Delete')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await SupabaseService.client
          .from('conversation_members')
          .delete()
          .eq('conversation_id', widget.conversationId)
          .eq('user_id', _myId);
      if (!mounted) return;
      context.go('/messages');
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failureText(context, error))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = (_person['display_name'] as String?)?.trim() ?? '';
    final username = (_person['username'] as String?)?.trim() ?? '';
    return Scaffold(
      backgroundColor: AppColors.lightTint,
      appBar: AppBar(
        backgroundColor: AppColors.lightTint,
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
        title: Text(_t('الحساب', 'Account')),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(failureText(context, _error),
                        textAlign: TextAlign.center),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  children: [
                    _identity(theme, name, username),
                    const SizedBox(height: 14),
                    _card(theme, [
                      _row(Icons.work_outline_rounded,
                          _t('التخصص', 'Specialty'), _specialtyLabel()),
                      _row(Icons.timeline_rounded,
                          _t('سنين الخبرة', 'Experience'), _yearsLabel()),
                      _row(Icons.place_outlined, _t('المدينة', 'City'),
                          _text('city')),
                      _row(Icons.folder_outlined, _t('المشاريع', 'Projects'),
                          _projectsLabel()),
                      _row(Icons.badge_outlined, _t('نوع الحساب', 'Account'),
                          _accountLabel()),
                      if (_phoneVisible && _phone.isNotEmpty)
                        _row(Icons.phone_outlined, _t('الموبايل', 'Phone'),
                            _phone,
                            ltr: true),
                    ]),
                    if (_links().isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _card(theme, _links()),
                    ],
                    if (_projects.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _card(theme, [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(
                              _t('شغل على ملفه', 'Work on their profile'),
                              style: theme.textTheme.labelLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                        for (final project in _projects)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
                            child: Row(
                              children: [
                                const Icon(Icons.folder_open_rounded,
                                    size: 17, color: AppColors.brandViolet),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    (project['name'] as String?) ?? '',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ]),
                    ],
                    if (_myId != widget.userId) ...[
                      const SizedBox(height: 14),
                      _card(theme, [
                        _action(
                          icon: Icons.notifications_off_outlined,
                          label: _t('كتم الإشعارات', 'Mute notifications'),
                          soon: true,
                          onTap: null,
                        ),
                        _action(
                          icon: Icons.flag_outlined,
                          label: _t('إبلاغ', 'Report'),
                          soon: true,
                          onTap: null,
                        ),
                        _action(
                          icon: _blocked
                              ? Icons.lock_open_rounded
                              : Icons.block_rounded,
                          label: _blocked
                              ? _t('إلغاء الحظر', 'Unblock')
                              : _t('حظر', 'Block'),
                          danger: !_blocked,
                          onTap: _busy ? null : _toggleBlock,
                        ),
                        _action(
                          icon: Icons.delete_outline_rounded,
                          label: _t('حذف المحادثة', 'Delete conversation'),
                          danger: true,
                          onTap: _deleteConversation,
                        ),
                      ]),
                    ],
                  ],
                ),
    );
  }

  String _text(String key) => (_person[key] as String?)?.trim() ?? '';

  String _specialtyLabel() {
    final specialty = _text('specialty');
    if (specialty.isEmpty) return _t('مش محدد', 'Not set');
    // Some profiles carry the field of work as a free label ("Flutter"), so an
    // unknown value is shown as it was written rather than blanked out.
    return switch (specialty) {
      'developer' => _t('مبرمج', 'Developer'),
      'designer' => _t('مصمم', 'Designer'),
      'marketing' => _t('تسويق', 'Marketing'),
      'content' => _t('محتوى', 'Content'),
      _ => specialty,
    };
  }

  String _yearsLabel() {
    final years = _person['years_experience'];
    final value = years is int ? years : int.tryParse('${years ?? ''}');
    if (value == null || value <= 0) return _t('مش محدد', 'Not set');
    return _t('$value سنين', '$value years');
  }

  String _projectsLabel() {
    final count = _projects.length;
    if (count == 0) return _t('مفيش مشاريع', 'No projects yet');
    final arabic = switch (count) {
      1 => 'مشروع واحد',
      2 => 'مشروعين',
      <= 10 => '$count مشاريع',
      _ => '$count مشروع',
    };
    return _t(arabic, '$count');
  }

  String _accountLabel() {
    final type = _text('account_type');
    return type == 'business'
        ? _t('بشغّل', 'Business owner')
        : _t('بشتغل', 'Skill owner');
  }

  List<Widget> _links() {
    final rows = <Widget>[];
    void add(String label, String key, IconData icon) {
      final value = _text(key);
      if (value.isEmpty) return;
      rows.add(_row(icon, label, _shortLink(value), ltr: true));
    }

    add('GitHub', 'github_url', Icons.code_rounded);
    add(_t('بورتفوليو', 'Portfolio'), 'portfolio_url', Icons.link_rounded);
    add('LinkedIn', 'linkedin_url', Icons.work_rounded);
    add(_t('موقع', 'Website'), 'website_url', Icons.public_rounded);
    add('X', 'x_url', Icons.alternate_email_rounded);
    return rows;
  }

  Widget _identity(ThemeData theme, String name, String username) {
    final isMe = _myId.isNotEmpty && _myId == widget.userId;
    return Column(
      children: [
        _cover(theme),
        const SizedBox(height: 10),
        Text(
          name.isEmpty ? username : name,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: const Color(0xFF1B2130),
          ),
        ),
        if (username.isNotEmpty)
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              '@$username',
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF8A93A8)),
            ),
          ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.brandViolet,
                  minimumSize: const Size.fromHeight(44),
                ),
                onPressed: () {
                  if (isMe) {
                    context.push('/edit-profile');
                    return;
                  }
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/messages');
                  }
                },
                icon: Icon(
                    isMe
                        ? Icons.edit_outlined
                        : Icons.chat_bubble_outline_rounded,
                    size: 17),
                label: Text(isMe
                    ? _t('تعديل الملف', 'Edit profile')
                    : _t('المحادثة', 'Conversation')),
              ),
            ),
            if (!isMe) ...[
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                    side: const BorderSide(color: AppColors.lightTintBorder),
                    foregroundColor: const Color(0xFF1B2130),
                  ),
                  onPressed: () => context.push('/user/${widget.userId}'),
                  icon: const Icon(Icons.person_outline_rounded, size: 17),
                  label: Text(_t('الملف الكامل', 'Full profile')),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _cover(ThemeData theme) {
    final coverUrl =
        (coverPublicUrl(_person['cover_path'] as String?) ?? '').trim();
    final isMe = _myId.isNotEmpty && _myId == widget.userId;
    return SizedBox(
      height: 196,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          GestureDetector(
            onTap: isMe ? _pickCover : null,
            child: Container(
              height: 150,
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: AppColors.brandGradient,
                image: coverUrl.isEmpty
                    ? null
                    : DecorationImage(
                        image: CachedNetworkImageProvider(coverUrl),
                        fit: BoxFit.cover,
                      ),
              ),
            ),
          ),
          if (isMe)
            PositionedDirectional(
              top: 10,
              end: 10,
              child: Material(
                color: Colors.white.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: _pickCover,
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_savingCover)
                          const SizedBox(
                            width: 13,
                            height: 13,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        else
                          const Icon(Icons.photo_camera_outlined,
                              size: 15, color: Color(0xFF1B2130)),
                        const SizedBox(width: 6),
                        Text(
                          _t('تغيير الغلاف', 'Change cover'),
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1B2130),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          PositionedDirectional(
            top: 104,
            start: 0,
            end: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.lightTintBorder),
                ),
                child: CircleAvatar(
                  radius: 39,
                  backgroundColor: const Color(0xFFEDF1FB),
                  backgroundImage: _avatarUrl.isNotEmpty
                      ? CachedNetworkImageProvider(_avatarUrl)
                      : null,
                  child: _avatarUrl.isEmpty
                      ? const Icon(Icons.person_rounded,
                          size: 40, color: Color(0xFF8A93A8))
                      : null,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(ThemeData theme, List<Widget> children) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.lightTintBorder),
      ),
      child: Column(children: children),
    );
  }

  Widget _row(IconData icon, String label, String value, {bool ltr = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.brandViolet),
          const SizedBox(width: 12),
          Text(
            label,
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF8A93A8)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Directionality(
              // A number and a link are read left to right whatever the page
              // direction is; without this the plus lands at the wrong end.
              textDirection:
                  ltr ? TextDirection.ltr : Directionality.of(context),
              child: Text(
                value,
                textAlign: ltr ? TextAlign.left : TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1B2130),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _action({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    bool danger = false,
    bool soon = false,
  }) {
    final color = danger
        ? const Color(0xFFD64545)
        : soon
            ? const Color(0xFF8A93A8)
            : const Color(0xFF1B2130);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            Icon(icon, size: 19, color: color),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            if (soon) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.lightChipTint,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  _t('قريباً', 'soon'),
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF8A93A8),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// A link reads as a place, not as a protocol: "github.com/abdo" beats the
  /// raw value that a long URL pushes off the row.
  String _shortLink(String raw) {
    var value = raw.trim();
    value = value.replaceFirst(RegExp(r'^https?://'), '');
    value = value.replaceFirst(RegExp(r'^www\.'), '');
    while (value.endsWith('/')) {
      value = value.substring(0, value.length - 1);
    }
    return value;
  }
}
