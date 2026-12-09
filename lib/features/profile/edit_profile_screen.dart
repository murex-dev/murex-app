import 'dart:async';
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
import '../auth/specialties.dart';
import '../auth/specialty_field.dart';
import '../../core/services/profile_media.dart';
import '../../core/services/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/storage_urls.dart';
import '../shell/murex_top_bar.dart';
import '../../core/data/local_profile_store.dart';
import '../../core/data/phone_verification.dart';
import '../../core/utils/bidi.dart';
import '../../shared/widgets/phone_field.dart';
import '../../shared/widgets/skills_picker.dart';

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
  final _years = TextEditingController();
  final _github = TextEditingController();
  final _portfolio = TextEditingController();
  final _linkedin = TextEditingController();
  final _website = TextEditingController();
  final _x = TextEditingController();
  final _phone = TextEditingController();

  String _accountType = 'skill';
  String _countryCode = '';
  String? _specialty;
  String? _specialtyOther;
  String? _workKind;
  bool _phoneVisible = false;

  // skills as a list, not a comma-separated sentence
  List<String> _selectedSkills = const [];

  // the phone is a country and a national number, never one free-text box
  PhoneCountry _phoneCountry = kPhoneCountries.first;
  String? _phoneError;
  bool _phoneVerified = false;
  bool _codeSent = false;
  String? _codeForDisplay;
  String? _codeError;
  bool _verifying = false;
  int _resendIn = 0;
  Timer? _resendTimer;
  final _code = TextEditingController();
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
    _resendTimer?.cancel();
    _code.dispose();
    for (final controller in [
      _displayName,
      _username,
      _bio,
      _country,
      _city,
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

  /// The editor always opens. The row it reads from may not exist yet, and the
  /// edit someone made last time may still be waiting to be sent; both cases
  /// end on a filled form rather than on an error page, because this is the
  /// screen a person needs when something else is wrong.
  Future<void> _load() async {
    var profile = <String, dynamic>{};
    try {
      final uid = SupabaseService.client.auth.currentUser?.id;
      if (uid != null) {
        final row = await SupabaseService.client
            .from('profiles')
            .select()
            .eq('id', uid)
            .maybeSingle();
        if (row != null) profile = Map<String, dynamic>.from(row);
      }
    } catch (_) {
      // no database, no session: the form still opens
    }
    final pending = await const LocalProfileStore().pending();
    if (pending.isNotEmpty) profile = {...profile, ...pending};

    String text(Object? value) => (value as String?)?.trim() ?? '';
    final skills = (profile['skills'] as List?)
            ?.map((skill) => skill.toString().trim())
            .where((skill) => skill.isNotEmpty)
            .toList() ??
        const <String>[];

    _displayName.text = text(profile['display_name']);
    _username.text = text(profile['username']);
    _bio.text = text(profile['bio']);
    _countryCode = text(profile['country']);
    _country.text = countryLabel(_countryCode);
    _city.text = text(profile['city']);
    _selectedSkills = skills;
    _years.text = profile['years_experience']?.toString() ?? '';
    _github.text = text(profile['github_url']);
    _portfolio.text = text(profile['portfolio_url']);
    _linkedin.text = text(profile['linkedin_url']);
    _website.text = text(profile['website_url']);
    _x.text = text(profile['x_url']);
    _accountType = text(profile['account_type']).isEmpty
        ? 'skill'
        : text(profile['account_type']);
    _specialty =
        text(profile['specialty']).isEmpty ? null : text(profile['specialty']);
    _specialtyOther = text(profile['specialty_other']).isEmpty
        ? null
        : text(profile['specialty_other']);
    _workKind = text(profile['business_kind']).isEmpty
        ? null
        : text(profile['business_kind']);
    _existingAvatarPath = text(profile['avatar_path']);
    _avatarUrl = avatarPublicUrl(_existingAvatarPath) ?? '';

    // the phone: from the pending edit, then the phones table
    var stored = text(profile['phone']);
    _phoneVisible = profile['phone_visible'] == true || _phoneVisible;
    if (stored.isEmpty) {
      try {
        final uid = SupabaseService.client.auth.currentUser?.id;
        if (uid != null) {
          final phoneRow = await SupabaseService.client
              .from('profile_phones')
              .select('phone, visible')
              .eq('user_id', uid)
              .maybeSingle();
          if (phoneRow != null) {
            stored = text(phoneRow['phone']);
            _phoneVisible = phoneRow['visible'] == true;
          }
        }
      } catch (_) {}
    }
    if (stored.isNotEmpty) {
      final matches = kPhoneCountries
          .where((c) => stored.startsWith(c.dial))
          .toList()
        ..sort((a, b) => b.dial.length.compareTo(a.dial.length));
      if (matches.isNotEmpty) {
        _phoneCountry = matches.first;
        _phone.text = stored.substring(_phoneCountry.dial.length);
      } else {
        _phone.text = stored;
      }
      _phoneVerified = await const PhoneVerification().isVerified(stored);
    }

    if (!mounted) return;
    setState(() => _loading = false);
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

  String? _urlError(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    final looksLikeLink = RegExp(
            r'^(https?://)?([a-z0-9-]+\.)+[a-z]{2,}(/\S*)?$',
            caseSensitive: false)
        .hasMatch(trimmed);
    if (!looksLikeLink) {
      return _t('اكتب لينك صح، مثال: ', 'That is not a link. For example: ') +
          ltr('github.com/you');
    }
    return null;
  }

  /// The governorate list for the country on this account.
  Future<void> _pickCity() async {
    final place = kPlaces.firstWhere(
      (p) => p.code == _countryCode,
      orElse: () => kPlaces.first,
    );
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.7,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
                child: Text(
                  _t('اختار محافظتك', 'Choose your governorate'),
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final governorate in place.governorates)
                      ListTile(
                        dense: true,
                        title: Text(governorate),
                        trailing: governorate == _city.text
                            ? const Icon(Icons.check_rounded,
                                color: AppColors.lightAccent)
                            : null,
                        onTap: () =>
                            Navigator.of(sheetContext).pop(governorate),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _city.text = picked);
  }

  /// A value the person cannot change here, shown the same way as the fields
  /// around it so the form still reads as one list.
  Widget _lockedField(String label, String value, {String? helper}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
                fontSize: 11.5, fontWeight: FontWeight.w700, color: muted),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF20263A) : const Color(0xFFF6F8FE),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: isDark
                      ? const Color(0xFF2A3147)
                      : const Color(0xFFE6EBF7)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value.isEmpty ? '—' : value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13.5,
                        color: isDark
                            ? const Color(0xFFF2F4FA)
                            : const Color(0xFF1B2130)),
                  ),
                ),
                Icon(Icons.lock_outline_rounded, size: 15, color: muted),
              ],
            ),
          ),
          if (helper != null)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child:
                  Text(helper, style: TextStyle(fontSize: 10.5, color: muted)),
            ),
        ],
      ),
    );
  }

  /// A row that opens a picker: a value you choose, never a box you type into.
  Widget _pickerRow(
    ThemeData theme,
    String label,
    String value,
    String hint,
    VoidCallback onTap,
  ) {
    final isDark = theme.brightness == Brightness.dark;
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478);
    final ink = isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
                fontSize: 11.5, fontWeight: FontWeight.w700, color: muted),
          ),
          const SizedBox(height: 6),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF20263A)
                      : const Color(0xFFF6F8FE),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: isDark
                          ? const Color(0xFF2A3147)
                          : const Color(0xFFE6EBF7)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        value.isEmpty ? hint : value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight:
                              value.isEmpty ? FontWeight.w500 : FontWeight.w700,
                          color: value.isEmpty ? muted : ink,
                        ),
                      ),
                    ),
                    Icon(Icons.expand_more_rounded, size: 18, color: muted),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The patch this screen writes, built once so the device copy and the
  /// database copy can never disagree.
  Map<String, dynamic> _patch(String? avatarPath, int? years) {
    final phone = toE164(_phoneCountry, _phone.text);
    return <String, dynamic>{
      'display_name': _displayName.text.trim(),
      'username': _username.text.trim().toLowerCase(),
      'bio': _bio.text.trim().isEmpty ? null : _bio.text.trim(),
      'city': _city.text.trim().isEmpty ? null : _city.text.trim(),
      'skills': _selectedSkills,
      'account_type': _accountType,
      'specialty': _accountType == 'skill' ? _specialty : null,
      'specialty_other':
          _accountType == 'skill' && _specialty == kOtherSpecialty
              ? _specialtyOther
              : null,
      'business_kind': _accountType == 'business' ? _workKind : null,
      'years_experience': _accountType == 'skill' ? years : null,
      'github_url': _cleanUrl(_github.text),
      'portfolio_url': _cleanUrl(_portfolio.text),
      'linkedin_url': _cleanUrl(_linkedin.text),
      'website_url': _cleanUrl(_website.text),
      'x_url': _cleanUrl(_x.text),
      if ((avatarPath ?? '').isNotEmpty) 'avatar_path': avatarPath,
      if (phone.isNotEmpty) 'phone': phone,
      if (phone.isNotEmpty) 'phone_visible': _phoneVisible,
    };
  }

  /// A link typed without a scheme is still a link; one that is not a link at
  /// all never reaches the database.
  String? _cleanUrl(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    return trimmed.startsWith('http') ? trimmed : 'https://$trimmed';
  }

  /// Saving never fails on the person. The edit lands on the device first, so
  /// it is real the moment the button is pressed, and the database is handed
  /// the same patch afterwards; when the database takes it the local copy is
  /// cleared, and when it does not the copy stays and is re-sent next time.
  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    final uid = SupabaseService.client.auth.currentUser?.id;
    setState(() => _saving = true);

    String? avatarPath;
    try {
      if (uid != null) avatarPath = await _uploadAvatar(uid);
    } catch (_) {
      // no storage yet: every other field still saves
    }
    final years = int.tryParse(_years.text.trim());
    final patch = _patch(avatarPath, years);
    await const LocalProfileStore().save(patch);

    var reachedServer = false;
    if (uid != null) {
      try {
        final profilePatch = Map<String, dynamic>.from(patch)
          ..remove('phone')
          ..remove('phone_visible');
        await SupabaseService.client
            .from('profiles')
            .update(profilePatch)
            .eq('id', uid);
        final phone = toE164(_phoneCountry, _phone.text);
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
        reachedServer = true;
      } catch (_) {
        // the database did not take it; the device copy already did
      }
    }
    if (reachedServer) await const LocalProfileStore().clear();

    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.t('profileSaved')),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
    context.pop();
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
      // the action stays reachable: pinned above the keyboard, never at the
      // end of a list the person has to scroll to find
      bottomNavigationBar: _loading || _loadError != null
          ? null
          : Container(
              // the bar reaches the screen edge with an opaque background, so
              // the page is hidden cleanly at its edge instead of showing
              // through a gap in half a line
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xFF171C2C)
                    : Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF1B2130)
                        .withValues(alpha: 0.06),
                    blurRadius: 16,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                child: FilledButton(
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
                      : Text(_t('حفظ', 'Save'),
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w800)),
                ),
              ),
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
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.fromLTRB(
                        18,
                        16,
                        18,
                        // the save bar is pinned at the bottom: the last
                        // section has to be able to scroll clear of it
                        72 +
                            MediaQuery.viewPaddingOf(context).bottom +
                            32 +
                            MediaQuery.viewInsetsOf(context).bottom),
                    children: [
                      Center(child: _avatarPicker(theme)),
                      const SizedBox(height: 18),
                      _card(theme, _t('البيانات الأساسية', 'Basics'),
                          _t('الاسم اللي الناس تشوفه', 'What people see'), [
                        _field(_displayName, _t('الاسم', 'Name'),
                            required: true),
                        _field(_username, _t('اسم المستخدم', 'Username'),
                            required: true,
                            helper: _t('حروف إنجليزية صغيرة وأرقام و _',
                                'lowercase letters, numbers and _')),
                        _field(_bio, _t('نبذة عنك', 'Bio'),
                            maxLines: 3,
                            hint: _t('مبرمج فلاتر بخبرة 3 سنين',
                                'Flutter developer, three years')),
                      ]),
                      _card(theme, _t('نوع الحساب', 'Account type'),
                          _t('بشتغل ولا بشغّل', 'Work or hire'), [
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
                        const SizedBox(height: 14),
                        if (_accountType == 'skill') ...[
                          SpecialtyField(
                            slug: _specialty,
                            other: _specialtyOther,
                            onChanged: (slug, other) => setState(() {
                              _specialty = slug;
                              _specialtyOther = other;
                            }),
                          ),
                          const SizedBox(height: 14),
                          _field(
                              _years, _t('سنين الخبرة', 'Years of experience'),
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
                                  child:
                                      Text(_t(entry.value.$1, entry.value.$2)),
                                ),
                            ],
                            onChanged: (value) =>
                                setState(() => _workKind = value),
                          ),
                      ]),
                      _card(theme, _t('المكان والمهارات', 'Place and skills'),
                          _t('فين ومبتعرف تعمل إيه', 'Where and what'), [
                        _lockedField(
                          _t('البلد', 'Country'),
                          _country.text.isEmpty
                              ? _t('مصر', 'Egypt')
                              : _country.text,
                          helper: _t(
                              'الدولة بتتحدد من اتصالك، ومش بتتعدل من هنا.',
                              'Set from your connection, not editable here.'),
                        ),
                        _pickerRow(
                          theme,
                          _t('المحافظة', 'Governorate'),
                          _city.text,
                          _t('اختار محافظتك', 'Choose your governorate'),
                          _pickCity,
                        ),
                        const SizedBox(height: 4),
                        SkillsPicker(
                          value: _selectedSkills,
                          onChanged: (skills) =>
                              setState(() => _selectedSkills = skills),
                        ),
                      ]),
                      _card(
                          theme,
                          _t('التواصل', 'Reach you'),
                          _t('رقمك، ومين يشوفه',
                              'Your number, and who sees it'),
                          [
                            _phoneBlock(theme),
                            const SizedBox(height: 4),
                            // the switch paints its own ink, and the card
                            // behind it is a decorated box: give it a
                            // transparent Material of its own so the tap is
                            // visible where the finger lands
                            Material(
                              type: MaterialType.transparency,
                              child: SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                activeThumbColor: AppColors.lightAccent,
                                activeTrackColor:
                                    AppColors.lightAccent.withValues(alpha: 0.5),
                                inactiveThumbColor: const Color(0xFF5B6478),
                                inactiveTrackColor: const Color(0xFFD7DCEA),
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
                            ),
                          ]),
                      _card(theme, _t('اللينكات', 'Links'),
                          _t('شغلك على النت', 'Your work online'), [
                        _field(_github, _t('جيت هاب', 'GitHub'),
                            hint: ltr('github.com/abdo707'),
                            validator: _urlError),
                        _field(_portfolio, _t('بورتفوليو', 'Portfolio'),
                            hint: ltr('behance.net/abdo707'),
                            validator: _urlError),
                        _field(_linkedin, _t('لينكد إن', 'LinkedIn'),
                            hint: ltr('linkedin.com/in/abdo707'),
                            validator: _urlError),
                        _field(_website, _t('موقعك', 'Website'),
                            hint: ltr('yourname.com'),
                            validator: _urlError),
                        _field(_x, _t('إكس', 'X'),
                            hint: ltr('x.com/abdo707'),
                            validator: _urlError),
                      ]),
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
          child: Text(_t('غيّر صورتك', 'Change photo')),
        ),
      ],
    );
  }

  bool _phoneComplete() {
    final digits = _phone.text.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.length == _phoneCountry.length;
  }

  Future<void> _sendCode() async {
    if (!_phoneComplete()) {
      setState(() => _phoneError = _t(
          'الرقم لازم يكون ${_phoneCountry.length} رقم بعد كود الدولة.',
          'The number needs ${_phoneCountry.length} digits after the code.'));
      return;
    }
    setState(() {
      _phoneError = null;
      _codeError = null;
      _verifying = true;
    });
    final e164 = toE164(_phoneCountry, _phone.text);
    final challenge = await const PhoneVerification().send(e164);
    if (!mounted) return;
    if (!challenge.ok) {
      setState(() {
        _verifying = false;
        _codeError = challenge.error;
      });
      return;
    }
    setState(() {
      _verifying = false;
      _codeSent = true;
      _codeForDisplay = challenge.codeForDisplay;
      _resendIn = 30;
    });
    _resendTimer?.cancel();
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendIn <= 1) {
        timer.cancel();
        setState(() => _resendIn = 0);
        return;
      }
      setState(() => _resendIn -= 1);
    });
  }

  Future<void> _confirmCode() async {
    final e164 = toE164(_phoneCountry, _phone.text);
    setState(() {
      _verifying = true;
      _codeError = null;
    });
    final ok = await const PhoneVerification().confirm(e164, _code.text);
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _verifying = false;
        _codeError = _t('الكود مش صح أو انتهت صلاحيته.',
            'That code is wrong or has expired.');
      });
      return;
    }
    final uid = SupabaseService.client.auth.currentUser?.id ?? '';
    await const PhoneVerification().remember(uid, e164);
    if (!mounted) return;
    setState(() {
      _verifying = false;
      _phoneVerified = true;
      _codeSent = false;
      _codeForDisplay = null;
      _code.clear();
    });
  }

  /// The number, its country, and the verification under it.
  Widget _phoneBlock(ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478);
    final ink = isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PhoneInput(
          country: _phoneCountry,
          onCountryChanged: (country) => setState(() {
            _phoneCountry = country;
            _phoneError = null;
            _phoneVerified = false;
            _codeSent = false;
            _codeForDisplay = null;
          }),
          controller: _phone,
          onChanged: (_) => setState(() {
            _phoneError = null;
            _codeSent = false;
            _codeForDisplay = null;
          }),
          error: _phoneError,
        ),
        const SizedBox(height: 10),
        if (_phoneVerified)
          Row(
            children: [
              const Icon(Icons.verified_rounded,
                  size: 17, color: Color(0xFF1D9BF0)),
              const SizedBox(width: 5),
              Text(
                _t('الرقم متأكد', 'Number verified'),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1D9BF0),
                ),
              ),
            ],
          )
        else
          Row(
            children: [
              TextButton.icon(
                onPressed: _verifying ? null : _sendCode,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  minimumSize: const Size(0, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.sms_outlined, size: 16),
                label: Text(
                  _codeSent
                      ? _t('ابعت كود تاني', 'Send another code')
                      : _t('أكّد الرقم', 'Verify the number'),
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w800),
                ),
              ),
              if (_resendIn > 0) ...[
                const SizedBox(width: 6),
                Text(
                  _t('تعيد المحاولة بعد $_resendIn ثانية',
                      'Try again in $_resendIn s'),
                  style: TextStyle(fontSize: 10.5, color: muted),
                ),
              ],
            ],
          ),
        if (_codeForDisplay != null)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.lightWarning.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded,
                    size: 14, color: AppColors.lightWarning),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _t('كود التجربة: ${ltr(_codeForDisplay!)} — بيظهر هنا لحد ما SMS يتوصل.',
                        'Pilot code: ${ltr(_codeForDisplay!)} — shown here until SMS is wired.'),
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? const Color(0xFFF2F4FA)
                            : const Color(0xFF1B2130)),
                  ),
                ),
              ],
            ),
          ),
        if (_codeSent) ...[
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _code,
                  keyboardType: TextInputType.number,
                  textDirection: TextDirection.ltr,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  style: TextStyle(fontSize: 15, letterSpacing: 3, color: ink),
                  decoration: InputDecoration(
                    isDense: true,
                    labelText: _t('الكود', 'Code'),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 48,
                child: FilledButton(
                  onPressed: _verifying ? null : _confirmCode,
                  child: Text(_t('تأكيد', 'Confirm')),
                ),
              ),
            ],
          ),
        ],
        if (_codeError != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded,
                    size: 13, color: AppColors.lightError),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    _codeError!,
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.lightError),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// A section: its heading sits on the page, and the surface under it holds
  /// only the fields. Headings inside cards made every group look like a
  /// separate screen; headings on the page make the form read as one.
  Widget _card(
      ThemeData theme, String title, String hint, List<Widget> children) {
    final isDark = theme.brightness == Brightness.dark;
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 4, 2, 8),
          child: Row(
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: isDark
                      ? const Color(0xFFF2F4FA)
                      : const Color(0xFF1B2130),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, color: muted),
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF171C2C) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: isDark
                    ? const Color(0xFF2A3147)
                    : AppColors.lightTintBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    bool number = false,
    int maxLines = 1,
    String? helper,
    String? hint,
    String? Function(String value)? validator,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 2, bottom: 6),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: theme.brightness == Brightness.dark
                    ? const Color(0xFF9AA3B7)
                    : const Color(0xFF5B6478),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              final text = value.text.trimLeft();
              // a Latin handle starts at the left, an Arabic name at the
              // right: a centred value reads as a placeholder either way, and
              // an empty field follows the script of its example
              final sample = text.isNotEmpty ? text : (hint ?? '');
              final latin = sample.isNotEmpty
                  ? RegExp(r'^[A-Za-z0-9]').hasMatch(sample)
                  : number || label == _t('اسم المستخدم', 'Username');
              return TextFormField(
        controller: controller,
        maxLines: maxLines,
        textAlign: latin ? TextAlign.left : TextAlign.right,
        keyboardType: number ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(
          hintText: hint,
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
              );
            },
          ),
        ],
      ),
    );
  }
}
