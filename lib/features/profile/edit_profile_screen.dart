import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/errors/failure_text.dart';
import '../../core/localization/app_localizations.dart';
import '../auth/places.dart';
import '../../core/services/profile_media.dart';
import '../../core/services/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/storage_urls.dart';
import '../shell/murex_top_bar.dart';

/// The whole identity in one place: who you are, what you do, where you are,
/// how to reach you, and the work you want to be found for.
///
/// The phone is not a column on profiles: it lives in profile_phones with its
/// own policies, so this screen reads and writes it there and never asks the
/// profiles row for it.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  final _displayName = TextEditingController();
  final _username = TextEditingController();
  final _bio = TextEditingController();
  final _country = TextEditingController();
  final _city = TextEditingController();
  final _skills = TextEditingController();
  final _years = TextEditingController();
  final _github = TextEditingController();
  final _portfolio = TextEditingController();
  final _linkedin = TextEditingController();
  final _website = TextEditingController();
  final _x = TextEditingController();
  final _phone = TextEditingController();

  String _accountType = 'skill';
  String? _specialty;
  String? _workKind;
  bool _phoneVisible = false;
  String _existingAvatarPath = '';
  String _avatarUrl = '';
  File? _avatarFile;
  bool _loading = true;
  bool _saving = false;
  Object? _loadError;

  String _t(String arabic, String english) =>
      Localizations.localeOf(context).languageCode == 'ar' ? arabic : english;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final controller in [
      _displayName,
      _username,
      _bio,
      _country,
      _city,
      _skills,
      _years,
      _github,
      _portfolio,
      _linkedin,
      _website,
      _x,
      _phone,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final uid = SupabaseService.client.auth.currentUser?.id;
      if (uid == null) {
        setState(() => _loading = false);
        return;
      }
      final row = await SupabaseService.client
          .from('profiles')
          .select()
          .eq('id', uid)
          .maybeSingle();
      final profile = row ?? const <String, dynamic>{};

      String text(Object? value) => (value as String?)?.trim() ?? '';
      final skills = (profile['skills'] as List?)
              ?.map((skill) => skill.toString())
              .where((skill) => skill.isNotEmpty)
              .join(', ') ??
          '';

      _displayName.text = text(profile['display_name']);
      _username.text = text(profile['username']);
      _bio.text = text(profile['bio']);
      _country.text = countryLabel(profile['country'] as String?);
      _city.text = text(profile['city']);
      _skills.text = skills;
      _years.text = profile['years_experience']?.toString() ?? '';
      _github.text = text(profile['github_url']);
      _portfolio.text = text(profile['portfolio_url']);
      _linkedin.text = text(profile['linkedin_url']);
      _website.text = text(profile['website_url']);
      _x.text = text(profile['x_url']);
      _accountType = text(profile['account_type']).isEmpty
          ? 'skill'
          : text(profile['account_type']);
      _specialty = text(profile['specialty']).isEmpty
          ? null
          : text(profile['specialty']);
      _workKind = text(profile['business_kind']).isEmpty
          ? null
          : text(profile['business_kind']);
      _existingAvatarPath = text(profile['avatar_path']);
      _avatarUrl = avatarPublicUrl(_existingAvatarPath) ?? '';

      // The phone lives in its own table; a database without it yet simply
      // leaves the field empty instead of failing the whole screen.
      try {
        final phoneRow = await SupabaseService.client
            .from('profile_phones')
            .select('phone, visible')
            .eq('user_id', uid)
            .maybeSingle();
        if (phoneRow != null) {
          _phone.text = text(phoneRow['phone']);
          _phoneVisible = phoneRow['visible'] == true;
        }
      } catch (_) {}

      if (!mounted) return;
      setState(() => _loading = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error;
        _loading = false;
      });
    }
  }

  Future<String?> _uploadAvatar(String uid) async {
    final file = _avatarFile;
    if (file == null) return _existingAvatarPath;
    try {
      return await ProfileMedia.uploadAvatar(uid, File(file.path));
    } catch (_) {
      return _existingAvatarPath;
    }
  }

  Future<void> _pickAvatar() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      imageQuality: 85,
    );
    if (picked == null) return;
    setState(() => _avatarFile = File(picked.path));
  }

  List<String> _skillList() => _skills.text
      .split(',')
      .map((skill) => skill.trim())
      .where((skill) => skill.isNotEmpty)
      .take(20)
      .toList();

  String? _urlError(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    if (!trimmed.startsWith('https://')) {
      return _t(
          'اللينك لازم يبدأ بـ https://', 'The link must start with https://');
    }
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    final uid = SupabaseService.client.auth.currentUser?.id;
    if (uid == null) return;
    setState(() => _saving = true);
    try {
      final avatarPath = await _uploadAvatar(uid);
      final years = int.tryParse(_years.text.trim());
      await SupabaseService.client.from('profiles').update({
        'display_name': _displayName.text.trim(),
        'username': _username.text.trim().toLowerCase(),
        'bio': _bio.text.trim().isEmpty ? null : _bio.text.trim(),
        'city': _city.text.trim().isEmpty ? null : _city.text.trim(),
        'skills': _skillList(),
        'account_type': _accountType,
        // one branch only, the same rule the sign-up trigger applies
        'specialty': _accountType == 'skill' ? _specialty : null,
        'business_kind': _accountType == 'business' ? _workKind : null,
        'years_experience': _accountType == 'skill' ? years : null,
        'github_url': _github.text.trim().isEmpty ? null : _github.text.trim(),
        'portfolio_url':
            _portfolio.text.trim().isEmpty ? null : _portfolio.text.trim(),
        'linkedin_url':
            _linkedin.text.trim().isEmpty ? null : _linkedin.text.trim(),
        'website_url':
            _website.text.trim().isEmpty ? null : _website.text.trim(),
        'x_url': _x.text.trim().isEmpty ? null : _x.text.trim(),
        if ((avatarPath ?? '').isNotEmpty) 'avatar_path': avatarPath,
      }).eq('id', uid);

      final phone = _phone.text.trim();
      if (phone.isEmpty) {
        await SupabaseService.client
            .from('profile_phones')
            .delete()
            .eq('user_id', uid);
      } else {
        await SupabaseService.client.from('profile_phones').upsert({
          'user_id': uid,
          'phone': phone,
          'visible': _phoneVisible,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        });
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.t('profileSaved'))),
      );
      context.pop();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failureText(context, error))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? AppColors.darkTint
          : AppColors.lightTint,
      appBar: MurexTopBar(
        showBack: true,
        onBack: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/profile');
          }
        },
        title: Text(_t('تعديل الملف', 'Edit profile')),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      failureText(context, _loadError),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                )
              : Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
                    children: [
                      Center(child: _avatarPicker(theme)),
                      const SizedBox(height: 18),
                      _section(theme, _t('البيانات الأساسية', 'Basics')),
                      _field(_displayName, _t('الاسم', 'Name'), required: true),
                      _field(_username, _t('اسم المستخدم', 'Username'),
                          required: true,
                          helper: _t('حروف إنجليزية صغيرة وأرقام و _',
                              'lowercase letters, numbers and _')),
                      _field(_bio, _t('نبذة عنك', 'Bio'), maxLines: 3),
                      _section(theme, _t('نوع الحساب', 'Account type')),
                      SegmentedButton<String>(
                        segments: [
                          // The two states of an account in his words, and
                          // the shadda is what tells them apart.
                          ButtonSegment(
                            value: 'skill',
                            label: Text(_t('بشتغل', 'Skill owner')),
                            icon: const Icon(Icons.code_rounded, size: 18),
                          ),
                          ButtonSegment(
                            value: 'business',
                            label: Text(_t('بشغّل', 'Business owner')),
                            icon: const Icon(Icons.business_center_outlined,
                                size: 18),
                          ),
                        ],
                        selected: {_accountType},
                        onSelectionChanged: (selection) =>
                            setState(() => _accountType = selection.first),
                      ),
                      const SizedBox(height: 12),
                      if (_accountType == 'skill') ...[
                        DropdownButtonFormField<String>(
                          initialValue: _specialty,
                          decoration: InputDecoration(
                            labelText: _t('التخصص', 'Specialty'),
                            border: const OutlineInputBorder(),
                          ),
                          items: [
                            for (final entry in const {
                              'developer': ('مبرمج', 'Developer'),
                              'designer': ('مصمم', 'Designer'),
                              'marketing': ('تسويق', 'Marketing'),
                              'content': ('محتوى', 'Content'),
                            }.entries)
                              DropdownMenuItem(
                                value: entry.key,
                                child: Text(_t(entry.value.$1, entry.value.$2)),
                              ),
                          ],
                          onChanged: (value) =>
                              setState(() => _specialty = value),
                        ),
                        const SizedBox(height: 12),
                        _field(_years, _t('سنين الخبرة', 'Years of experience'),
                            number: true),
                      ] else
                        DropdownButtonFormField<String>(
                          initialValue: _workKind,
                          decoration: InputDecoration(
                            labelText: _t('نوع الشغل', 'Kind of work'),
                            border: const OutlineInputBorder(),
                          ),
                          items: [
                            for (final entry in const {
                              'company': ('شركة', 'Company'),
                              'project': ('مشروع', 'Project'),
                              'hiring': ('بأشغّل حد', 'Hiring'),
                            }.entries)
                              DropdownMenuItem(
                                value: entry.key,
                                child: Text(_t(entry.value.$1, entry.value.$2)),
                              ),
                          ],
                          onChanged: (value) =>
                              setState(() => _workKind = value),
                        ),
                      _section(
                          theme, _t('المكان والمهارات', 'Place and skills')),
                      _lockedField(
                        _t('البلد', 'Country'),
                        _country.text,
                        helper: _t(
                            'الدولة بتتحدد من اتصالك، ومش بتتعدل من هنا.',
                            'Set from your connection, not editable here.'),
                      ),
                      _field(_city, _t('المحافظة', 'Governorate')),
                      _field(_skills, _t('المهارات', 'Skills'),
                          helper:
                              _t('افصل بينهم بفاصلة', 'Separate with commas')),
                      _section(theme, _t('التواصل', 'Reach you')),
                      _phoneField(),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _phoneVisible,
                        onChanged: (value) =>
                            setState(() => _phoneVisible = value),
                        title: Text(_t('إظهار الرقم على الملف',
                            'Show the number on my profile')),
                        subtitle: Text(
                          _t('الرقم مخفي افتراضيًا ولا يشوفه غيرك.',
                              'Hidden by default; only you see it.'),
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                      _section(theme, _t('اللينكات', 'Links')),
                      _field(_github, 'GitHub', validator: _urlError),
                      _field(_portfolio, _t('بورتفوليو', 'Portfolio'),
                          validator: _urlError),
                      _field(_linkedin, 'LinkedIn', validator: _urlError),
                      _field(_website, _t('موقع', 'Website'),
                          validator: _urlError),
                      _field(_x, 'X', validator: _urlError),
                      const SizedBox(height: 22),
                      FilledButton(
                        onPressed: _saving ? null : _save,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                          backgroundColor: AppColors.lightAccent,
                        ),
                        child: _saving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(_t('حفظ', 'Save')),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _avatarPicker(ThemeData theme) {
    ImageProvider? image;
    if (_avatarFile != null) {
      image = FileImage(_avatarFile!);
    } else if (_avatarUrl.isNotEmpty) {
      image = CachedNetworkImageProvider(_avatarUrl);
    }
    return Column(
      children: [
        GestureDetector(
          onTap: _pickAvatar,
          child: Stack(
            alignment: Alignment.bottomRight,
            children: [
              CircleAvatar(
                radius: 44,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                backgroundImage: image,
                child: image == null
                    ? Icon(Icons.person_outline_rounded,
                        size: 34, color: theme.colorScheme.onSurfaceVariant)
                    : null,
              ),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(
                  color: AppColors.lightAccent,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.camera_alt_rounded,
                    size: 15, color: Colors.white),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _pickAvatar,
          child: Text(_t('تغيير الصورة', 'Change photo')),
        ),
      ],
    );
  }

  Widget _phoneField() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: _phone,
        keyboardType: TextInputType.phone,
        textDirection: TextDirection.ltr,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9+]')),
          LengthLimitingTextInputFormatter(16),
        ],
        decoration: InputDecoration(
          labelText: _t('رقم الموبايل', 'Phone'),
          hintText: '+2010...',
          border: const OutlineInputBorder(),
        ),
        validator: (value) {
          final trimmed = (value ?? '').trim();
          if (trimmed.isEmpty) return null;
          // the database stores E.164 only, so the field says the same thing
          if (!RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(trimmed)) {
            return _t('اكتب الرقم بالكود الدولي، مثال +201060291032',
                'Use the country code, for example +201060291032');
          }
          return null;
        },
      ),
    );
  }

  Widget _section(ThemeData theme, String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w800,
          color: theme.colorScheme.onSurface,
        ),
      ),
    );
  }

  /// A value the person cannot change here, shown the same way as the fields
  /// around it so the form still reads as one list.
  Widget _lockedField(String label, String value, {String? helper}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          helperText: helper,
          border: const OutlineInputBorder(),
          suffixIcon: const Icon(Icons.lock_outline_rounded, size: 18),
        ),
        child: Text(value.isEmpty ? '—' : value),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    bool number = false,
    int maxLines = 1,
    String? helper,
    String? Function(String value)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: number ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          helperText: helper,
          border: const OutlineInputBorder(),
        ),
        validator: (value) {
          final trimmed = (value ?? '').trim();
          if (required && trimmed.isEmpty) {
            return _t('مطلوب', 'Required');
          }
          if (number && trimmed.isNotEmpty && int.tryParse(trimmed) == null) {
            return _t('رقم فقط', 'Numbers only');
          }
          if (validator != null && trimmed.isNotEmpty) {
            return validator(trimmed);
          }
          return null;
        },
      ),
    );
  }
}
