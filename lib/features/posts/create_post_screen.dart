import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/auth_service.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/supabase_client.dart';
import '../../core/state/feed_refresh.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/storage_urls.dart';
import '../../shared/widgets/shimmer.dart';

/// Composer: the text is the surface, the author is visible, media sits in a
/// grid above the toolbar, and publishing is the primary action in the bar.
class CreatePostScreen extends ConsumerStatefulWidget {
  const CreatePostScreen({super.key});

  @override
  ConsumerState<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends ConsumerState<CreatePostScreen> {
  static const _draftKey = 'post_draft_v1';
  static const _maxLength = 5000;

  final _bodyController = TextEditingController();
  XFile? _image;
  bool _publishing = false;
  String _visibility = 'public';
  Map<String, dynamic>? _foundDraft;
  String _name = '';
  String _handle = '';
  String? _avatarUrl;

  @override
  void initState() {
    super.initState();
    _loadDraft();
    _loadMe();
  }

  @override
  void dispose() {
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _loadMe() async {
    final user = AuthService().currentUser;
    if (user == null) return;
    final meta = user.userMetadata ?? const <String, dynamic>{};
    if (!mounted) return;
    setState(() {
      _name = (meta['display_name'] as String?)?.trim() ?? '';
      _handle = (meta['username'] as String?)?.trim() ?? '';
    });
    try {
      final row = await SupabaseService.client
          .from('profiles')
          .select('display_name, username, avatar_path')
          .eq('id', user.id)
          .maybeSingle();
      if (row == null || !mounted) return;
      final map = Map<String, dynamic>.from(row as Map);
      setState(() {
        _name = (map['display_name'] as String?)?.trim().isNotEmpty == true
            ? (map['display_name'] as String).trim()
            : _name;
        _handle = (map['username'] as String?)?.trim().isNotEmpty == true
            ? (map['username'] as String).trim()
            : _handle;
        _avatarUrl = avatarPublicUrl(map['avatar_path'] as String?);
      });
    } catch (_) {
      // The header falls back to the session's own name.
    }
  }

  Future<void> _loadDraft() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_draftKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final draft = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      if (draft['body'] == null && draft['visibility'] == null) return;
      if (!mounted) return;
      setState(() => _foundDraft = draft);
    } catch (_) {
      await prefs.remove(_draftKey);
    }
  }

  void _restoreDraft() {
    final draft = _foundDraft;
    if (draft == null) return;
    setState(() {
      _bodyController.text = (draft['body'] as String?) ?? '';
      _visibility = (draft['visibility'] as String?) ?? 'public';
      _foundDraft = null;
    });
  }

  Future<void> _discardDraft() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_draftKey);
    if (mounted) setState(() => _foundDraft = null);
  }

  Future<void> _saveDraft() async {
    final l10n = AppLocalizations.of(context);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _draftKey,
      jsonEncode({
        'body': _bodyController.text,
        'visibility': _visibility,
        'saved_at': DateTime.now().toIso8601String(),
      }),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.t('draftSaved'))));
  }

  Future<void> _pickImage(ImageSource source) async {
    final picked = await ImagePicker().pickImage(
      source: source,
      imageQuality: AppConstants.imageQuality,
      maxWidth: AppConstants.imageMaxWidth,
    );
    if (picked != null && mounted) setState(() => _image = picked);
  }

  Future<void> _choosePrivacy() async {
    final l10n = AppLocalizations.of(context);
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  l10n.t('whoSees'),
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            _PrivacyTile(
              icon: Icons.public,
              title: l10n.t('privacyPublic'),
              subtitle: l10n.t('privacyPublicHint'),
              selected: _visibility == 'public',
              onTap: () => Navigator.pop(sheetContext, 'public'),
            ),
            _PrivacyTile(
              icon: Icons.people_outline,
              title: l10n.t('privacyFollowers'),
              subtitle: l10n.t('privacyFollowersHint'),
              selected: _visibility == 'followers',
              onTap: () => Navigator.pop(sheetContext, 'followers'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (chosen != null && mounted) setState(() => _visibility = chosen);
  }

  bool get _canPublish =>
      !_publishing &&
      (_bodyController.text.trim().isNotEmpty || _image != null);

  Future<void> _publish() async {
    if (!_canPublish) return;
    final userId = AuthService().currentUser?.id;
    if (userId == null) return;
    setState(() => _publishing = true);
    String? imagePath;
    if (_image != null) {
      try {
        final path = '$userId/${DateTime.now().millisecondsSinceEpoch}.jpg';
        await SupabaseService.client.storage
            .from(AppConstants.postsBucket)
            .upload(path, File(_image!.path));
        imagePath = path;
      } catch (_) {
        imagePath = null;
      }
    }
    try {
      await SupabaseService.client.from('posts').insert({
        'author_id': userId,
        'body': _bodyController.text.trim(),
        'image_path': imagePath,
        'kind': imagePath != null ? 'image' : 'text',
        'visibility': _visibility,
      });
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_draftKey);
      bumpFeedRefresh();
      if (mounted) context.go('/home');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).t('postFailed')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final length = _bodyController.text.length;
    final showCounter = length > _maxLength * 0.8;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.pop(),
        ),
        titleSpacing: 0,
        title: Text(
          l10n.t('newPost'),
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
        ),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: _PublishButton(
              enabled: _canPublish,
              busy: _publishing,
              label: l10n.t('publish'),
              onTap: _publish,
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_foundDraft != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppColors.lightTint,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.lightTintBorder),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.history,
                                size: 17, color: AppColors.brandViolet),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.t('draftFound'),
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                            TextButton(
                              onPressed: _restoreDraft,
                              child: Text(l10n.t('draftRestore')),
                            ),
                            IconButton(
                              onPressed: _discardDraft,
                              icon: const Icon(Icons.close, size: 17),
                            ),
                          ],
                        ),
                      ),
                    Row(
                      children: [
                        GradientRing(
                          size: 46,
                          thickness: 2,
                          spin: false,
                          child: CircleAvatar(
                            radius: 20,
                            backgroundColor: AppColors.lightTint,
                            backgroundImage: (_avatarUrl ?? '').isNotEmpty
                                ? NetworkImage(_avatarUrl!)
                                : null,
                            child: (_avatarUrl ?? '').isEmpty
                                ? Text(
                                    _name.isNotEmpty
                                        ? _name.characters.first
                                        : '؟',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.brandBlue,
                                    ),
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _name.isEmpty ? l10n.t('you') : _name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF1B2130),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  if (_handle.isNotEmpty)
                                    Text(
                                      '@$_handle',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: Color(0xFF8A93A8),
                                      ),
                                    ),
                                  if (_handle.isNotEmpty)
                                    const Text(' · ',
                                        style: TextStyle(
                                            fontSize: 11.5,
                                            color: Color(0xFF8A93A8))),
                                  Icon(
                                    _visibility == 'public'
                                        ? Icons.public
                                        : Icons.people_outline,
                                    size: 12,
                                    color: const Color(0xFF8A93A8),
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    _visibility == 'public'
                                        ? l10n.t('privacyPublic')
                                        : l10n.t('privacyFollowers'),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: Color(0xFF8A93A8),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final prompt in [
                          l10n.t('promptIdea'),
                          l10n.t('promptProject'),
                          l10n.t('promptQuestion'),
                        ])
                          _PromptChip(
                            label: prompt,
                            onTap: () {
                              final text = _bodyController.text;
                              final needsSpace =
                                  text.isNotEmpty && !text.endsWith(' ');
                              _bodyController.text =
                                  '$text${needsSpace ? ' ' : ''}$prompt ';
                              _bodyController.selection =
                                  TextSelection.fromPosition(TextPosition(
                                      offset: _bodyController.text.length));
                              setState(() {});
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFDFDFF),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.lightTintBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextField(
                        controller: _bodyController,
                        expands: true,
                        minLines: null,
                        maxLines: null,
                        maxLength: _maxLength,
                        textAlignVertical: TextAlignVertical.top,
                        style: const TextStyle(
                          fontSize: 15.5,
                          height: 1.5,
                          color: Color(0xFF1B2130),
                        ),
                        decoration: InputDecoration(
                          hintText: l10n.t('whatsNew'),
                          hintStyle: const TextStyle(
                            fontSize: 15.5,
                            height: 1.5,
                            color: Color(0xFFA6AEC0),
                          ),
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 4),
                          counterText: '',
                        ),
                        onChanged: (_) => setState(() {}),
                              ),
                            ),
                            if (_image != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: _MediaTile(
                                  file: _image!,
                                  onRemove: () =>
                                      setState(() => _image = null),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: _AddTile(
                        label: l10n.t('addMedia'),
                        onTap: () => _pickImage(ImageSource.gallery),
                        compact: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Color(0xFFEEF1F8))),
              ),
              child: Row(
                children: [
                  _ToolButton(
                    icon: Icons.image_outlined,
                    tooltip: l10n.t('pickFromGallery'),
                    onTap: () => _pickImage(ImageSource.gallery),
                  ),
                  _ToolButton(
                    icon: Icons.photo_camera_outlined,
                    tooltip: l10n.t('pickFromCamera'),
                    onTap: () => _pickImage(ImageSource.camera),
                  ),
                  _DraftButton(
                    label: l10n.t('saveDraft'),
                    onTap: _saveDraft,
                  ),
                  const Spacer(),
                  if (showCounter)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: Text(
                        '$length/$_maxLength',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: length >= _maxLength
                              ? AppColors.lightError
                              : const Color(0xFF8A93A8),
                        ),
                      ),
                    ),
                  InkWell(
                    onTap: _choosePrivacy,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.lightTint,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.lightTintBorder),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _visibility == 'public'
                                ? Icons.public
                                : Icons.people_outline,
                            size: 14,
                            color: AppColors.brandBlue,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _visibility == 'public'
                                ? l10n.t('privacyPublic')
                                : l10n.t('privacyFollowers'),
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.brandBlue,
                            ),
                          ),
                          const Icon(Icons.expand_more,
                              size: 15, color: AppColors.brandBlue),
                        ],
                      ),
                    ),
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

class _PublishButton extends StatelessWidget {
  const _PublishButton({
    required this.enabled,
    required this.busy,
    required this.label,
    required this.onTap,
  });

  final bool enabled;
  final bool busy;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: 36,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          gradient: enabled ? AppColors.brandGradient : null,
          color: enabled ? null : const Color(0xFFEDF1FA),
          borderRadius: BorderRadius.circular(20),
        ),
        child: busy
            ? const SizedBox(
                width: 15,
                height: 15,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white),
              )
            : Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: enabled ? Colors.white : const Color(0xFF66708A),
                ),
              ),
      ),
    );
  }
}

class _MediaTile extends StatelessWidget {
  const _MediaTile({required this.file, required this.onRemove});

  final XFile file;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 104,
      height: 104,
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.file(
              File(file.path),
              width: 104,
              height: 104,
              fit: BoxFit.cover,
            ),
          ),
          PositionedDirectional(
            top: 5,
            end: 5,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(
                  color: Color(0xCC101827),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.close, size: 13, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({
    required this.label,
    required this.onTap,
    this.compact = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: compact ? 74 : 104,
        height: compact ? 74 : 104,
        decoration: BoxDecoration(
          color: AppColors.lightTint,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.lightTintBorder),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_photo_alternate_outlined,
                size: compact ? 19 : 22, color: AppColors.brandBlue),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF5B6478),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: Icon(icon, size: 20, color: const Color(0xFF5B6478)),
        ),
      ),
    );
  }
}

class _PrivacyTile extends StatelessWidget {
  const _PrivacyTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: AppColors.brandBlue),
      title: Text(title,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 11.5)),
      trailing: selected
          ? const Icon(Icons.check_circle, color: AppColors.brandBlue, size: 20)
          : null,
    );
  }
}

class _PromptChip extends StatelessWidget {
  const _PromptChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.lightTintBorder),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF5B6478),
          ),
        ),
      ),
    );
  }
}

class _DraftButton extends StatelessWidget {
  const _DraftButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: [
            const Icon(Icons.save_outlined, size: 17, color: Color(0xFF5B6478)),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF5B6478),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
