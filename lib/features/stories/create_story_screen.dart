import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/services/auth_service.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/supabase_client.dart';
import '../../core/localization/app_localizations.dart';

/// Create a story (spec §11): photo + text + optional project link.
/// Stories expire after 24 hours (expires_at = now + 24h).
class CreateStoryScreen extends ConsumerStatefulWidget {
  const CreateStoryScreen({super.key});

  @override
  ConsumerState<CreateStoryScreen> createState() => _CreateStoryScreenState();
}

class _CreateStoryScreenState extends ConsumerState<CreateStoryScreen> {
  final _textController = TextEditingController();
  final _linkController = TextEditingController();
  XFile? _image;
  bool _publishing = false;

  @override
  void dispose() {
    _textController.dispose();
    _linkController.dispose();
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

  Future<void> _publish() async {
    if (_publishing) return;
    final userId = AuthService().currentUser?.id;
    if (userId == null) return;
    setState(() => _publishing = true);
    String? imageUrl;
    if (_image != null) {
      try {
        final path =
            '$userId/${DateTime.now().millisecondsSinceEpoch}.jpg';
        await SupabaseService.client.storage
            .from(AppConstants.storiesBucket)
            .upload(path, File(_image!.path));
        imageUrl = SupabaseService.client.storage
            .from(AppConstants.storiesBucket)
            .getPublicUrl(path);
      } catch (_) {
        imageUrl = null;
      }
    }
    try {
      await SupabaseService.client.from('stories').insert({
        'author_id': userId,
        'text': _textController.text.trim(),
        'image_url': imageUrl,
        'project_url': _linkController.text.trim().isEmpty
            ? null
            : _linkController.text.trim(),
        'expires_at':
            DateTime.now().add(const Duration(hours: 24)).toIso8601String(),
      });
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
      appBar: AppBar(title: Text(l10n.t('createStory'))),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_image != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(
                    File(_image!.path),
                    height: 240,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                )
              else
                OutlinedButton.icon(
                  onPressed: _pickImage,
                  icon: const Icon(Icons.image_outlined),
                  label: Text(l10n.t('addPhoto')),
                ),
              if (_image != null) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => setState(() => _image = null),
                  icon: const Icon(Icons.close),
                  label: Text(l10n.t('close')),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _textController,
                decoration: InputDecoration(
                  hintText: l10n.t('storyText'),
                ),
                maxLines: 4,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _linkController,
                decoration: InputDecoration(
                  hintText: l10n.t('projectLink'),
                ),
                keyboardType: TextInputType.url,
              ),
              const Spacer(),
              FilledButton(
                onPressed: _publishing ? null : _publish,
                child: _publishing
                    ? Text(l10n.t('publishing'))
                    : Text(l10n.t('publish')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
