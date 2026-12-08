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
import '../../shared/widgets/gradient_button.dart';

/// Create a post (spec §10): text and/or an image, with a visibility choice
/// and a local draft. The image is uploaded to the `posts` bucket; if the
/// upload fails the post still goes out as text-only instead of failing.
class CreatePostScreen extends ConsumerStatefulWidget {
  const CreatePostScreen({super.key});

  @override
  ConsumerState<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends ConsumerState<CreatePostScreen> {
  static const _draftKey = 'post_draft_v1';

  final _bodyController = TextEditingController();
  XFile? _image;
  bool _publishing = false;
  String _visibility = 'public';
  Map<String, dynamic>? _foundDraft;

  @override
  void initState() {
    super.initState();
    _loadDraft();
  }

  @override
  void dispose() {
    _bodyController.dispose();
    super.dispose();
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
      // A corrupt draft is not worth a crash: drop it.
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

  Future<void> _pickImage() async {
    final l10n = AppLocalizations.of(context);
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(l10n.t('pickFromGallery')),
              onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(l10n.t('pickFromCamera')),
              onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final picked = await ImagePicker().pickImage(
      source: source,
      imageQuality: AppConstants.imageQuality,
      maxWidth: AppConstants.imageMaxWidth,
    );
    if (picked != null && mounted) {
      setState(() => _image = picked);
    }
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
        // store the path, not a URL: the schema keeps bucket-relative paths
        imagePath = path;
      } catch (_) {
        // Continue without the image rather than blocking the post.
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

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.t('createPost')),
        actions: [
          IconButton(
            tooltip: l10n.t('saveDraft'),
            onPressed: _saveDraft,
            icon: const Icon(Icons.bookmark_border),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_foundDraft != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.lightTint,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.lightTintBorder),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.history, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.t('draftFound'),
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      TextButton(
                        onPressed: _restoreDraft,
                        child: Text(l10n.t('draftRestore')),
                      ),
                      IconButton(
                        onPressed: _discardDraft,
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: TextField(
                  controller: _bodyController,
                  decoration: InputDecoration(
                    hintText: l10n.whatsHappening,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                  ),
                  maxLines: null,
                  expands: true,
                  maxLength: 5000,
                  buildCounter: (context,
                          {required currentLength,
                          required isFocused,
                          required maxLength}) =>
                      currentLength > 4500
                          ? Text('$currentLength / $maxLength',
                              style: const TextStyle(fontSize: 11))
                          : null,
                  textAlignVertical: TextAlignVertical.top,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              if (_image != null) ...[
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.file(
                        File(_image!.path),
                        height: 200,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Material(
                        color: Colors.black54,
                        shape: const CircleBorder(),
                        child: IconButton(
                          iconSize: 18,
                          color: Colors.white,
                          onPressed: () => setState(() => _image = null),
                          icon: const Icon(Icons.close),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ChoiceChip(
                            avatar: const Icon(Icons.public, size: 16),
                            label: Text(l10n.t('privacyPublic')),
                            selected: _visibility == 'public',
                            onSelected: (_) =>
                                setState(() => _visibility = 'public'),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            avatar: const Icon(Icons.people_outline, size: 16),
                            label: Text(l10n.t('privacyFollowers')),
                            selected: _visibility == 'followers',
                            onSelected: (_) =>
                                setState(() => _visibility = 'followers'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickImage,
                    icon: const Icon(Icons.image_outlined),
                    label: Text(l10n.t('addPhoto')),
                  ),
                  const Spacer(),
                  if (length > 0)
                    Text('$length',
                        style: const TextStyle(
                            fontSize: 11, color: Color(0xFF8A93A8))),
                  const SizedBox(width: 8),
                  GradientButton(
                    onPressed: _canPublish ? _publish : null,
                    busy: _publishing,
                    expand: false,
                    height: 40,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Text(l10n.t('publish')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
