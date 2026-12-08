import '../../core/services/auth_service.dart';
import '../../core/services/supabase_client.dart';

/// Who to suggest on explore, and why.
///
/// The old version read the `profile_cards` view with no ordering at all, so
/// the list was whatever order the table happened to be in. This ranks on what
/// the schema actually holds today:
///
///  * shared skills          3 points each, capped at 9
///  * shared circles         4 points each
///  * follows you            5 points
///  * posted in the last 30 days   2 points, plus 1 for a current streak
///  * recently joined        1 point as a tie-breaker
///
/// Each result carries a [reason] so the card can say why it is there instead
/// of showing an unexplained list.
Future<List<Map<String, dynamic>>> loadSuggestedPeople() async {
  final me = AuthService().currentUser?.id;
  final client = SupabaseService.client;

  List<String> listOf(dynamic raw) => raw is List
      ? raw.map((value) => value.toString()).where((v) => v.isNotEmpty).toList()
      : const [];

  var mySkills = <String>[];
  var myCircleIds = <String>[];
  var followedIds = <String>{};
  var followerIds = <String>{};
  final sharedCircles = <String, int>{};

  try {
    if (me != null) {
      final mine = await client
          .from('profiles')
          .select('skills')
          .eq('id', me)
          .maybeSingle();
      mySkills = (mine?['skills'] as List?)
              ?.map((skill) => skill.toString().toLowerCase())
              .toList() ??
          const [];
    }
  } catch (_) {}

  try {
    if (me != null) {
      final rows =
          await client.from('circle_members').select('circle_id').eq('user_id', me);
      myCircleIds = (rows as List)
          .map((row) => (row as Map)['circle_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();
    }
  } catch (_) {}

  try {
    if (myCircleIds.isNotEmpty) {
      final rows = await client
          .from('circle_members')
          .select('user_id, circle_id')
          .inFilter('circle_id', myCircleIds);
      for (final row in rows as List) {
        final map = Map<String, dynamic>.from(row as Map);
        final id = map['user_id']?.toString() ?? '';
        if (id.isEmpty || id == me) continue;
        sharedCircles[id] = (sharedCircles[id] ?? 0) + 1;
      }
    }
  } catch (_) {}

  try {
    if (me != null) {
      final rows =
          await client.from('follows').select('following_id').eq('follower_id', me);
      followedIds = (rows as List)
          .map((row) => (row as Map)['following_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();
      final back =
          await client.from('follows').select('follower_id').eq('following_id', me);
      followerIds = (back as List)
          .map((row) => (row as Map)['follower_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();
    }
  } catch (_) {}

  final activeIds = <String>{};
  try {
    final since = DateTime.now()
        .toUtc()
        .subtract(const Duration(days: 30))
        .toIso8601String();
    final rows = await client
        .from('posts')
        .select('author_id')
        .gte('created_at', since)
        .limit(200);
    for (final row in rows as List) {
      final id = (row as Map)['author_id']?.toString() ?? '';
      if (id.isNotEmpty) activeIds.add(id);
    }
  } catch (_) {}

  final streaking = <String>{};
  try {
    final rows = await client
        .from('streaks')
        .select('user_id, current_streak')
        .gte('current_streak', 1)
        .limit(200);
    for (final row in rows as List) {
      final map = Map<String, dynamic>.from(row as Map);
      final id = map['user_id']?.toString() ?? '';
      if (id.isNotEmpty) streaking.add(id);
    }
  } catch (_) {}

  final rows = await client
      .from('profiles')
      .select(
          'id, display_name, username, avatar_path, bio, skills, current_learning, created_at')
      .limit(60);

  final people = <Map<String, dynamic>>[];
  for (final row in rows as List) {
    final person = Map<String, dynamic>.from(row as Map);
    final id = person['id']?.toString() ?? '';
    if (id.isEmpty || id == me || followedIds.contains(id)) continue;

    final skills = listOf(person['skills']);
    // keep the skill as the person wrote it, compare case-insensitively
    final shared = skills
        .where((skill) => mySkills.contains(skill.toLowerCase()))
        .toList();
    final circles = sharedCircles[id] ?? 0;

    var score = 0;
    score += (shared.length * 3).clamp(0, 9);
    score += circles * 4;
    if (followerIds.contains(id)) score += 5;
    if (activeIds.contains(id)) score += 2;
    if (streaking.contains(id)) score += 1;

    final reason = shared.isNotEmpty
        ? '${shared.take(2).join(' · ')} مشتركة معاك'
        : circles > 0
            ? 'معاك في $circles دائرة'
            : followerIds.contains(id)
                ? 'بيتابعك'
                : activeIds.contains(id)
                    ? 'نشط على MuRex'
                    : '';

    people.add({
      ...person,
      'shared_skills': shared,
      'score': score,
      'reason': reason,
    });
  }

  people.sort((a, b) {
    final byScore = (b['score'] as int).compareTo(a['score'] as int);
    if (byScore != 0) return byScore;
    final aDate = DateTime.tryParse(a['created_at']?.toString() ?? '');
    final bDate = DateTime.tryParse(b['created_at']?.toString() ?? '');
    if (aDate != null && bDate != null) return bDate.compareTo(aDate);
    return 0;
  });

  return people.take(10).toList();
}
