import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../shared/providers/theme_mode_provider.dart';
import '../../shared/widgets/language_switch.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/forward_chevron.dart';
import '../../core/data/active_role.dart';

/// Settings.
///
/// Every control on this page writes to something that exists: the profile
/// row, the user_settings row, the auth user, or local state. Anything the
/// schema cannot hold yet is left out rather than shown as a switch that
/// quietly does nothing.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _loading = true;
  bool _isPrivate = false;
  String _whoCanMessage = 'everyone';
  int _blockedCount = 0;
  String _username = '';
  String _displayName = '';
  String _email = '';
  final Set<String> _busy = <String>{};

  final Map<String, bool> _notify = <String, bool>{
    'notify_likes': true,
    'notify_comments': true,
    'notify_follows': true,
    'notify_messages': true,
    'notify_replies': true,
    'notify_circles': true,
  };

  SupabaseClient get _db => Supabase.instance.client;
  String? get _uid {
    try {
      return _db.auth.currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = _uid;
    if (uid == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final profile = await _db
          .from('profiles')
          .select('username, display_name, is_private')
          .eq('id', uid)
          .maybeSingle();
      final settings = await _db
          .from('user_settings')
          .select(
            'who_can_message, notify_likes, notify_comments, notify_follows, '
            'notify_messages, notify_replies, notify_circles',
          )
          .eq('user_id', uid)
          .maybeSingle();
      final blocked =
          await _db.from('blocks').select('blocked_id').eq('blocker_id', uid);
      if (!mounted) return;
      setState(() {
        _username = (profile?['username'] as String?) ?? '';
        _displayName = (profile?['display_name'] as String?) ?? '';
        _isPrivate = (profile?['is_private'] as bool?) ?? false;
        if (settings != null) {
          _whoCanMessage =
              (settings['who_can_message'] as String?) ?? 'everyone';
          for (final key in _notify.keys) {
            _notify[key] = (settings[key] as bool?) ?? true;
          }
        }
        _blockedCount = (blocked as List).length;
        _email = _db.auth.currentUser?.email ?? '';
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _writeProfile(Map<String, dynamic> values, String key) async {
    final uid = _uid;
    if (uid == null) return;
    setState(() => _busy.add(key));
    try {
      await _db.from('profiles').update(values).eq('id', uid);
    } catch (_) {
      if (!mounted) return;
      _toast(_l(context, 'مقدرتش أحفظ التغيير', 'Could not save that'));
      await _load();
    } finally {
      if (mounted) setState(() => _busy.remove(key));
    }
  }

  Future<void> _writeSettings(Map<String, dynamic> values, String key) async {
    final uid = _uid;
    if (uid == null) return;
    setState(() => _busy.add(key));
    try {
      final existing = await _db
          .from('user_settings')
          .select('user_id')
          .eq('user_id', uid)
          .maybeSingle();
      if (existing == null) {
        await _db.from('user_settings').insert({'user_id': uid, ...values});
      } else {
        await _db.from('user_settings').update(values).eq('user_id', uid);
      }
    } catch (_) {
      if (!mounted) return;
      _toast(_l(context, 'مقدرتش أحفظ التغيير', 'Could not save that'));
      await _load();
    } finally {
      if (mounted) setState(() => _busy.remove(key));
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final themeMode = ref.watch(themeModeProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? AppColors.darkTint
          : AppColors.lightTint,
      body: SafeArea(
        bottom: false,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 40),
                children: [
                  _Header(
                    title: _l(context, 'الإعدادات', 'Settings'),
                    onBack: () => context.pop(),
                  ),
                  const SizedBox(height: 20),

                  // ── الحساب ─────────────────────────────────────────────
                  _SectionLabel(_l(context, 'الحساب', 'Account')),
                  _Card(
                    children: [
                      _Row(
                        icon: Icons.person_outline_rounded,
                        title:
                            _l(context, 'الاسم واليوزر', 'Name and username'),
                        // never a lone "@": with nothing saved yet the row
                        // asks for the name instead of printing punctuation
                        subtitle: [
                          if (_displayName.isNotEmpty) _displayName,
                          if (_username.isNotEmpty) '@$_username',
                        ].isEmpty
                            ? _l(context, 'كمّل بياناتك', 'Add your name')
                            : [
                                if (_displayName.isNotEmpty) _displayName,
                                if (_username.isNotEmpty) '@$_username',
                              ].join(' · '),
                        onTap: () => context.push('/complete-profile'),
                      ),
                      _Divider(),
                      // the role is chosen once and the app never offers to
                      // change it: the account says who you are, and carries no
                      // control that would suggest otherwise
                      _Row(
                        icon: Icons.badge_outlined,
                        title: _l(context, 'دورك', 'Your role'),
                        subtitle: ref.watch(activeRoleProvider) ==
                                ActiveRole.client
                            ? _l(
                                context,
                                'بتشغّل · صاحب مشروع أو شركة',
                                'Hire · project or company owner')
                            : _l(
                                context,
                                'بتشتغل · مبرمج أو صاحب مهارة',
                                'Work · developer or skilled'),
                      ),
                      _Divider(),
                      _Row(
                        icon: Icons.alternate_email_rounded,
                        title: _l(context, 'البريد الإلكتروني', 'Email'),
                        subtitle: _email,
                        onTap: _email == '' ? null : () => _showEmailSheet(),
                      ),
                      _Divider(),
                      _Row(
                        icon: Icons.lock_outline_rounded,
                        title: _l(context, 'كلمة المرور', 'Password'),
                        subtitle: _l(
                          context,
                          'غيّرها في أي وقت',
                          'Change it any time',
                        ),
                        onTap: _showPasswordSheet,
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // ── الخصوصية ───────────────────────────────────────────
                  _SectionLabel(_l(context, 'الخصوصية', 'Privacy')),
                  _Card(
                    children: [
                      _SwitchRow(
                        icon: Icons.lock_person_outlined,
                        title: _l(context, 'حساب خاص', 'Private account'),
                        subtitle: _l(
                          context,
                          'مشاريعك تظهر للمتابعين بس',
                          'Your projects show to followers only',
                        ),
                        value: _isPrivate,
                        busy: _busy.contains('private'),
                        onChanged: (value) {
                          setState(() => _isPrivate = value);
                          _writeProfile({'is_private': value}, 'private');
                        },
                      ),
                      _Divider(),
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          16,
                          14,
                          16,
                          16,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _l(
                                context,
                                'مين يقدر يبعتلك رسالة',
                                'Who can message you',
                              ),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: cs.onSurface,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _Segmented<String>(
                              segments: [
                                (
                                  'everyone',
                                  _l(context, 'الكل', 'Everyone'),
                                  Icons.public_rounded,
                                ),
                                (
                                  'followers',
                                  _l(context, 'المتابعين', 'Followers'),
                                  Icons.group_outlined,
                                ),
                                (
                                  'nobody',
                                  _l(context, 'محدش', 'Nobody'),
                                  Icons.block_rounded,
                                ),
                              ],
                              value: _whoCanMessage,
                              onChanged: (value) {
                                setState(() => _whoCanMessage = value);
                                _writeSettings(
                                  {'who_can_message': value},
                                  'who',
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      _Divider(),
                      _Row(
                        icon: Icons.person_off_outlined,
                        title: _l(context, 'المحظورين', 'Blocked'),
                        subtitle: _blockedCount == 0
                            ? _l(context, 'مفيش حد محظور', 'Nobody blocked')
                            : _l(
                                context,
                                '$_blockedCount حساب',
                                '$_blockedCount accounts',
                              ),
                        onTap: () => _showBlockedSheet(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // ── الإشعارات ──────────────────────────────────────────
                  _SectionLabel(_l(context, 'الإشعارات', 'Notifications')),
                  _Card(
                    children: [
                      _SwitchRow(
                        icon: Icons.favorite_outline_rounded,
                        title: _l(context, 'الإعجابات', 'Likes'),
                        value: _notify['notify_likes']!,
                        onChanged: (v) => _toggleNotify('notify_likes', v),
                      ),
                      _Divider(),
                      _SwitchRow(
                        icon: Icons.mode_comment_outlined,
                        title: _l(context, 'التعليقات', 'Comments'),
                        value: _notify['notify_comments']!,
                        onChanged: (v) => _toggleNotify('notify_comments', v),
                      ),
                      _Divider(),
                      _SwitchRow(
                        icon: Icons.reply_rounded,
                        title: _l(context, 'الردود', 'Replies'),
                        value: _notify['notify_replies']!,
                        onChanged: (v) => _toggleNotify('notify_replies', v),
                      ),
                      _Divider(),
                      _SwitchRow(
                        icon: Icons.person_add_alt_rounded,
                        title: _l(context, 'المتابعات', 'Follows'),
                        value: _notify['notify_follows']!,
                        onChanged: (v) => _toggleNotify('notify_follows', v),
                      ),
                      _Divider(),
                      _SwitchRow(
                        icon: Icons.chat_bubble_outline_rounded,
                        title: _l(context, 'الرسائل', 'Messages'),
                        value: _notify['notify_messages']!,
                        onChanged: (v) => _toggleNotify('notify_messages', v),
                      ),
                      _Divider(),
                      _SwitchRow(
                        icon: Icons.groups_outlined,
                        title: _l(context, 'الدواير', 'Circles'),
                        value: _notify['notify_circles']!,
                        onChanged: (v) => _toggleNotify('notify_circles', v),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // ── المظهر واللغة ──────────────────────────────────────
                  _SectionLabel(
                    _l(context, 'المظهر واللغة', 'Appearance and language'),
                  ),
                  _Card(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _l(context, 'المظهر', 'Appearance'),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: cs.onSurface,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _Segmented<ThemeMode>(
                              segments: [
                                (
                                  ThemeMode.system,
                                  _l(context, 'النظام', 'System'),
                                  Icons.brightness_auto_rounded,
                                ),
                                (
                                  ThemeMode.light,
                                  _l(context, 'فاتح', 'Light'),
                                  Icons.light_mode_rounded,
                                ),
                                (
                                  ThemeMode.dark,
                                  _l(context, 'غامق', 'Dark'),
                                  Icons.dark_mode_rounded,
                                ),
                              ],
                              value: themeMode,
                              onChanged: (value) => ref
                                  .read(themeModeProvider.notifier)
                                  .setMode(value),
                            ),
                            const SizedBox(height: 20),
                            Text(
                              _l(context, 'اللغة', 'Language'),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: cs.onSurface,
                              ),
                            ),
                            const SizedBox(height: 12),
                            const Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: LanguageSwitch(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // ── البيانات ───────────────────────────────────────────
                  _SectionLabel(_l(context, 'البيانات', 'Data')),
                  _Card(
                    children: [
                      _Row(
                        icon: Icons.cleaning_services_outlined,
                        title: _l(context, 'مسح الكاش', 'Clear cache'),
                        subtitle: _l(
                          context,
                          'الصور المؤقتة بس، مفيش حاجة بتتمسح من حسابك',
                          'Temporary images only, nothing leaves your account',
                        ),
                        onTap: () {
                          PaintingBinding.instance.imageCache.clear();
                          PaintingBinding.instance.imageCache.clearLiveImages();
                          _toast(_l(context, 'الكاش اتمسح', 'Cache cleared'));
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // ── تحت خالص ───────────────────────────────────────────
                  _Card(
                    children: [
                      _Row(
                        icon: Icons.logout_rounded,
                        title: _l(context, 'تسجيل الخروج', 'Log out'),
                        onTap: _confirmLogOut,
                      ),
                      _Divider(),
                      _Row(
                        icon: Icons.delete_forever_outlined,
                        title: _l(context, 'حذف الحساب', 'Delete account'),
                        subtitle: _l(
                          context,
                          'بيحتاج تأكيد، ومش متاح من التطبيق لسه',
                          'Needs confirmation, not available in the app yet',
                        ),
                        danger: true,
                        onTap: _showDeleteInfo,
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: Text(
                      'MuRex 0.1.0',
                      style: TextStyle(fontSize: 12, color: cs.outline),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  void _toggleNotify(String key, bool value) {
    setState(() => _notify[key] = value);
    _writeSettings({key: value}, key);
  }

  Future<void> _confirmLogOut() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_l(context, 'تسجيل الخروج؟', 'Log out?')),
        content: Text(
          _l(
            context,
            'هتحتاج تسجل دخول تاني عشان ترجع.',
            'You will need to sign in again.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_l(context, 'إلغاء', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_l(context, 'خروج', 'Log out')),
          ),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await _db.auth.signOut(scope: SignOutScope.global);
    } catch (_) {
      if (!mounted) return;
      _toast(_l(context, 'مقدرتش أسجل الخروج', 'Could not log out'));
      return;
    }
    if (mounted) context.go('/login');
  }

  void _showDeleteInfo() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_l(context, 'حذف الحساب', 'Delete account')),
        content: Text(
          _l(
            context,
            'حذف الحساب بيمسح كل حاجة نهائي، وعشان كده محتاج يتنفذ على السيرفر. '
                'الخطوة دي لسه مش موصولة في التطبيق، فمش هحطلك زرار بيعمل نفسه. '
                'لو محتاج تحذف حسابك دلوقتي، ابعتهالي وهعملهالك.',
            'Deleting an account removes everything for good, so it has to run '
                'on the server. That step is not wired into the app yet, so '
                'there is no button here pretending otherwise. Ask and it can '
                'be done for you.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_l(context, 'تمام', 'Got it')),
          ),
        ],
      ),
    );
  }

  Future<void> _showEmailSheet() async {
    final controller = TextEditingController(text: _email);
    final formKey = GlobalKey<FormState>();
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: _SheetShell(
          title: _l(context, 'تغيير البريد', 'Change email'),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _l(
                    context,
                    'هنبعت لينك تأكيد على العنوان الجديد، والعنوان القديم يفضل شغال لحد ما تأكده.',
                    'A confirmation link goes to the new address. The old one '
                        'keeps working until you confirm.',
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: controller,
                  keyboardType: TextInputType.emailAddress,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(
                    labelText: _l(context, 'البريد الجديد', 'New email'),
                  ),
                  validator: (value) {
                    final text = (value ?? '').trim();
                    if (!text.contains('@') || !text.contains('.')) {
                      return _l(
                          context, 'اكتب بريد صحيح', 'Enter a valid email');
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 50,
                  child: FilledButton(
                    onPressed: () {
                      if (formKey.currentState?.validate() ?? false) {
                        Navigator.pop(context, true);
                      }
                    },
                    child: Text(_l(context, 'أرسل لينك التأكيد', 'Send link')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (sent != true) return;
    final email = controller.text.trim();
    try {
      await _db.auth.updateUser(UserAttributes(email: email));
      if (!mounted) return;
      _toast(
        _l(
          context,
          'بعتنالك لينك على $email',
          'Confirmation link sent to $email',
        ),
      );
    } catch (_) {
      if (!mounted) return;
      _toast(_l(context, 'مقدرتش أغير البريد', 'Could not change the email'));
    }
  }

  Future<void> _showPasswordSheet() async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final change = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: _SheetShell(
          title: _l(context, 'كلمة مرور جديدة', 'New password'),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: controller,
                  obscureText: true,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(
                    labelText: _l(context, 'كلمة المرور', 'Password'),
                    helperText: _l(
                      context,
                      '8 حروف على الأقل',
                      'At least 8 characters',
                    ),
                  ),
                  validator: (value) => (value ?? '').length < 8
                      ? _l(context, '8 حروف على الأقل', 'At least 8 characters')
                      : null,
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 50,
                  child: FilledButton(
                    onPressed: () {
                      if (formKey.currentState?.validate() ?? false) {
                        Navigator.pop(context, true);
                      }
                    },
                    child: Text(_l(context, 'احفظ', 'Save')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (change != true) return;
    try {
      await _db.auth.updateUser(
        UserAttributes(password: controller.text.trim()),
      );
      if (!mounted) return;
      _toast(_l(context, 'كلمة المرور اتغيرت', 'Password changed'));
    } catch (_) {
      if (!mounted) return;
      _toast(
        _l(context, 'مقدرتش أغير كلمة المرور', 'Could not change the password'),
      );
    }
  }

  void _showBlockedSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _BlockedSheet(
        onChanged: (count) => setState(() => _blockedCount = count),
      ),
    );
  }
}

// ─────────────────────────── blocked list ──────────────────────────────────

class _BlockedSheet extends StatefulWidget {
  const _BlockedSheet({required this.onChanged});

  final ValueChanged<int> onChanged;

  @override
  State<_BlockedSheet> createState() => _BlockedSheetState();
}

class _BlockedSheetState extends State<_BlockedSheet> {
  bool _loading = true;
  List<Map<String, dynamic>> _rows = const [];

  String? get _uid => Supabase.instance.client.auth.currentUser?.id;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = _uid;
    if (uid == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final rows = await Supabase.instance.client
          .from('blocks')
          .select(
              'blocked_id, profiles!blocks_blocked_id_fkey(username, display_name)')
          .eq('blocker_id', uid);
      if (!mounted) return;
      setState(() {
        _rows = (rows as List).cast<Map<String, dynamic>>();
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _rows = const [];
        _loading = false;
      });
    }
  }

  Future<void> _unblock(String blockedId) async {
    final uid = _uid;
    if (uid == null) return;
    try {
      await Supabase.instance.client
          .from('blocks')
          .delete()
          .eq('blocker_id', uid)
          .eq('blocked_id', blockedId);
      widget.onChanged(_rows.length - 1);
      await _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _l(context, 'مقدرتش ألغي الحظر', 'Could not unblock'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return _SheetShell(
      title: _l(context, 'المحظورين', 'Blocked'),
      child: _loading
          ? const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          : _rows.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Text(
                      _l(
                        context,
                        'مفيش حد محظور. لو حظرت حد هتلاقيه هنا وتقدر ترجعه.',
                        'Nobody blocked. Anyone you block shows up here and you '
                            'can undo it.',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.6,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final row in _rows)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          radius: 18,
                          backgroundColor: cs.surfaceContainerHighest,
                          child: Icon(
                            Icons.person_rounded,
                            size: 18,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        title: Text(
                          _blockedName(row),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        trailing: TextButton(
                          onPressed: () =>
                              _unblock(row['blocked_id'] as String),
                          child: Text(_l(context, 'إلغاء الحظر', 'Unblock')),
                        ),
                      ),
                  ],
                ),
    );
  }

  String _blockedName(Map<String, dynamic> row) {
    final profile = row['profiles'];
    if (profile is Map) {
      final display = profile['display_name'] as String?;
      if (display != null && display.trim().isNotEmpty) return display;
      final username = profile['username'] as String?;
      if (username != null && username.trim().isNotEmpty) return '@$username';
    }
    return _l(context, 'حساب', 'Account');
  }
}

// ─────────────────────────── small pieces ──────────────────────────────────

String _l(BuildContext context, String ar, String en) =>
    Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

class _SheetShell extends StatelessWidget {
  const _SheetShell({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(20, 10, 20, 28),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: cs.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: cs.onSurface,
              ),
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        IconButton(
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back_rounded),
          style: IconButton.styleFrom(
            backgroundColor: cs.surfaceContainerHighest,
            foregroundColor: cs.onSurface,
          ),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: cs.onSurface,
          ),
        ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(6, 0, 6, 10),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(children: children),
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 52,
      color:
          Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.4),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tint = danger ? cs.error : cs.onSurface;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 14),
        child: Row(
          children: [
            Icon(icon,
                size: 20, color: danger ? cs.error : cs.onSurfaceVariant),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: tint,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (onTap != null)
              ForwardChevron(color: cs.outlineVariant),
          ],
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.busy = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 12, 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: cs.onSurfaceVariant),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (busy)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _Segmented<T> extends StatelessWidget {
  const _Segmented({
    required this.segments,
    required this.value,
    required this.onChanged,
  });

  final List<(T, String, IconData)> segments;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (final segment in segments)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(segment.$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color:
                        segment.$1 == value ? cs.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        segment.$3,
                        size: 16,
                        color: segment.$1 == value
                            ? cs.onSurface
                            : cs.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          segment.$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: segment.$1 == value
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: segment.$1 == value
                                ? cs.onSurface
                                : cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
