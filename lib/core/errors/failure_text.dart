import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// What actually went wrong, in one sentence a person can act on.
///
/// Every action used to answer with one blanket line about the server not being
/// ready, whatever had happened. A missing table, a missing column, a refused
/// permission and a lost connection are four different problems and only one of
/// them is ours to fix in the database, so they get four different sentences.
String failureText(BuildContext context, Object? error) {
  final ar = Localizations.localeOf(context).languageCode == 'ar';
  String pick(String arabic, String english) => ar ? arabic : english;

  if (error is PostgrestException) {
    final code = error.code ?? '';
    // undefined_table / undefined_column / schema cache miss: the migration
    // that adds this feature has not run on the database yet.
    if (code == '42P01' || code == '42703' || code == 'PGRST205') {
      return pick(
        'الميزة دي محتاجة تحديث في قاعدة البيانات ولسه ما اتطبقش.',
        'This needs a database update that has not been applied yet.',
      );
    }
    if (code == '42501' || code == 'PGRST301') {
      return pick(
        'مالكش صلاحية تعمل ده.',
        'You are not allowed to do that.',
      );
    }
    if (code == '23505') {
      return pick('العنصر ده موجود بالفعل.', 'That already exists.');
    }
    if (code == 'PGRST116') {
      return pick('مش لاقي العنصر ده.', 'That item no longer exists.');
    }
    final message = error.message.trim();
    final lower = message.toLowerCase();
    // The database speaks in its own words; a person should not have to read
    // "permission denied for table events" to learn they cannot see this yet.
    if (lower.contains('permission denied') || lower.contains('row-level')) {
      return pick('مالكش صلاحية تعمل ده.', 'You are not allowed to do that.');
    }
    if (lower.contains('does not exist') || lower.contains('could not find')) {
      return pick(
        'الميزة دي محتاجة تحديث في قاعدة البيانات ولسه ما اتطبقش.',
        'This needs a database update that has not been applied yet.',
      );
    }
    if (message.isNotEmpty && message.length <= 140) return message;
  }
  if (error is AuthException) {
    return pick(
      'الجلسة انتهت. سجّل الدخول تاني.',
      'Your session ended. Sign in again.',
    );
  }
  if (error is SocketException || error is TimeoutException) {
    return pick('مفيش اتصال بالإنترنت.', 'No connection.');
  }
  return pick(
    'حصل خطأ غير متوقع.',
    'Something unexpected went wrong.',
  );
}
