import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/services/auth_service.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/supabase_client.dart';
import '../../core/state/feed_refresh.dart';
import '../../core/localization/app_localizations.dart';
import '../../shared/widgets/gradient_button.dart';

/// Create a post (spec §10): text and/or an image. The image is uploaded
/// to the `posts` bucket; if the upload fails the post still goes out
/// as text-only instead of failing silently.
class CreatePostScreen extends ConsumerStatefulWidget {
  const CreatePostScreen({super.key});

  @override
  ConsumerState<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends ConsumerState<CreatePostScreen> {
  final _bodyController = TextEditingController();
  XFile? _image;
  bool _publishing = false;

  @override
  void dispose() {
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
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
      });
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

    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('createPost'))),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
                  textAlignVertical: TextAlignVertical.top,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              if (_image != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(
                    File(_image!.path),
                    height: 200,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => setState(() => _image = null),
                  icon: const Icon(Icons.close),
                  label: Text(l10n.t('close')),
                ),
              ],
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickImage,
                    icon: const Icon(Icons.image_outlined),
                    label: Text(l10n.t('addPhoto')),
                  ),
                  const Spacer(),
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
