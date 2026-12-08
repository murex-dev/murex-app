import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/auth_errors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/supabase_client.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/routing/app_router.dart';
import '../../core/utils/storage_urls.dart';
import 'auth_provider.dart';
import '../../shared/widgets/shimmer.dart';
import '../../shared/widgets/gradient_button.dart';

/// Complete-profile screen (spec §9): username, display name, optional bio
/// and avatar. Prefills from the existing `profiles` row when there is one.
class CompleteProfileScreen extends ConsumerStatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  ConsumerState<CompleteProfileScreen> createState() =>
      _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends ConsumerState<CompleteProfileScreen> {
  static final _usernamePattern = RegExp(r'^[a-zA-Z0-9_]{3,30}$');

  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _bioController = TextEditingController();
  final _picker = ImagePicker();

  XFile? _avatarFile;
  String? _existingAvatarUrl;
  String? _existingAvatarPath;
  bool _prefilled = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    // the profile row is created on the server during sign-up, so a value
    // cached before that (null) would leave every field empty
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(myProfileProvider);
    });
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _displayNameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  /// Fill the fields once from the existing profile row (if any).
  void _prefillIfNeeded(AsyncValue<Map<String, dynamic>?> profileState) {
    if (_prefilled) return;
    final profile = profileState.valueOrNull;
    if (profile == null) return;
    _prefilled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _usernameController.text = (profile['username'] as String?) ?? '';
        _displayNameController.text =
            (profile['display_name'] as String?) ?? '';
        _bioController.text = (profile['bio'] as String?) ?? '';
        _existingAvatarPath =
            (profile['avatar_path'] ?? profile['avatar_url']) as String?;
        _existingAvatarUrl = avatarPublicUrl(_existingAvatarPath);
      });
    });
  }

  Future<void> _pickAvatar() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: AppConstants.imageQuality,
      maxWidth: AppConstants.imageMaxWidth,
    );
    if (picked == null) return;
    setState(() => _avatarFile = picked);
  }

  String? _validateUsername(String? value) {
    final l10n = AppLocalizations.of(context);
    final username = value?.trim() ?? '';
    if (username.isEmpty) return l10n.t('usernameRequired');
    if (!_usernamePattern.hasMatch(username)) {
      return l10n.t('usernameInvalid');
    }
    return null;
  }

  String? _validateDisplayName(String? value) {
    final l10n = AppLocalizations.of(context);
    if ((value?.trim() ?? '').isEmpty) {
      return l10n.t('displayNameRequired');
    }
    return null;
  }

  /// Uploads the picked avatar to the `avatars` bucket. Returns the storage
  /// path (the schema stores paths, not URLs), or null when the upload fails
  /// (missing bucket/table, offline, ...). A failed upload never blocks
  /// saving the profile.
  Future<String?> _uploadAvatar(String uid) async {
    final file = _avatarFile;
    if (file == null) return _existingAvatarPath;
    try {
      final path = '$uid/avatar.jpg';
      await SupabaseService.client.storage
          .from(AppConstants.avatarsBucket)
          .upload(
            path,
            File(file.path),
            fileOptions: const FileOptions(upsert: true),
          );
      return path;
    } catch (_) {
      // keep the photo that is already there rather than writing null over it
      return _existingAvatarPath;
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    final service = ref.read(authServiceProvider);
    final uid = service.currentUser?.id;
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.t('loginToContinue'))),
      );
      if (mounted) context.go('/login');
      return;
    }
    setState(() => _saving = true);
    try {
      final avatarPath = await _uploadAvatar(uid);
      await service.upsertProfile(
        username: _usernameController.text.trim().toLowerCase(),
        displayName: _displayNameController.text.trim(),
        bio: _bioController.text.trim().isEmpty
            ? null
            : _bioController.text.trim(),
        avatarPath: avatarPath,
      );
      if (!mounted) return;
      ref.read(routerNotifierProvider).markProfileComplete();
      ref.invalidate(myProfileProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.t('profileSaved'))),
      );
      context.go('/home');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.t(AuthErrors.friendly(e)))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final profileState = ref.watch(myProfileProvider);
    _prefillIfNeeded(profileState);
    final loadingProfile = profileState.isLoading && !_prefilled;

    ImageProvider? avatarImage;
    if (_avatarFile != null) {
      avatarImage = FileImage(File(_avatarFile!.path));
    } else if (_existingAvatarUrl != null && _existingAvatarUrl!.isNotEmpty) {
      avatarImage = NetworkImage(_existingAvatarUrl!);
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('completeProfile'))),
      body: SafeArea(
        child: loadingProfile
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 8),
                      Center(
                        child: Stack(
                          children: [
                            GradientRing(
                              size: 106,
                              thickness: 2,
                              child: CircleAvatar(
                                radius: 48,
                                backgroundImage: avatarImage,
                                child: avatarImage == null
                                    ? const Icon(Icons.person, size: 48)
                                    : null,
                              ),
                            ),
                            PositionedDirectional(
                              bottom: 0,
                              end: 0,
                              child: Material(
                                color: theme.colorScheme.primary,
                                shape: const CircleBorder(),
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: _saving ? null : _pickAvatar,
                                  child: const Padding(
                                    padding: EdgeInsets.all(8),
                                    child: Icon(
                                      Icons.camera_alt,
                                      size: 18,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: TextButton(
                          onPressed: _saving ? null : _pickAvatar,
                          child: Text(l10n.t('addPhoto')),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _usernameController,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.username],
                        decoration: InputDecoration(
                          labelText: l10n.username,
                          prefixIcon: const Icon(Icons.alternate_email),
                          border: const OutlineInputBorder(),
                        ),
                        validator: _validateUsername,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _displayNameController,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: l10n.displayName,
                          prefixIcon: const Icon(Icons.person_outline),
                          border: const OutlineInputBorder(),
                        ),
                        validator: _validateDisplayName,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _bioController,
                        maxLines: 4,
                        minLines: 3,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          labelText: l10n.t('bio'),
                          alignLabelWithHint: true,
                          prefixIcon: const Icon(Icons.notes_outlined),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 24),
                      GradientButton(
              pill: true,
                        onPressed: _saving ? null : _submit,
                        busy: _saving,
                        child: Text(l10n.t('saveProfile')),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
