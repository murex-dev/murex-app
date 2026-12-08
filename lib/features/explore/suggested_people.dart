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
///  * same city              6 points, only when both profiles carry one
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
  String? myCity;
  var myCircleIds = <String>[];
  var followedIds = <String>{};
  var followerIds = <String>{};
  final sharedCircles = <String, int>{};

  try {
    if (me != null) {
      final mine = await client
          .from('profiles')
          .select('*')
          .eq('id', me)
          .maybeSingle();
      mySkills = (mine?['skills'] as List?)
              ?.map((skill) => skill.toString().toLowerCase())
              .toList() ??
          const [];
      final city = mine?['city']?.toString().trim();
      myCity = (city == null || city.isEmpty) ? null : city;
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
        .filter('deleted_at', 'is', null)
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
      // * so the card can show the account type and the city when they exist,
      // without breaking before the migration lands
      .select('*')
      .limit(60);

  // how much each person has actually shipped, so the card can say it
  final works = <String, int>{};
  try {
    final ids = (rows as List)
        .map((row) => (row as Map)['id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toList();
    if (ids.isNotEmpty) {
      final projectRows = await client
          .from('projects')
          .select('owner_id')
          .inFilter('owner_id', ids)
          .limit(500);
      for (final row in projectRows as List) {
        final owner = (row as Map)['owner_id']?.toString() ?? '';
        if (owner.isEmpty) continue;
        works[owner] = (works[owner] ?? 0) + 1;
      }
    }
  } catch (_) {}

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

    final city = person['city']?.toString().trim() ?? '';
    final sameCity = myCity != null && city.isNotEmpty && city == myCity;

    var score = 0;
    // the city is a bucket, not a distance: same city first, then the signals
    if (sameCity) score += 6;
    score += (shared.length * 3).clamp(0, 9);
    score += circles * 4;
    if (followerIds.contains(id)) score += 5;
    if (activeIds.contains(id)) score += 2;
    if (streaking.contains(id)) score += 1;

    // plain words about what is actually shared, in the order it matters
    final reason = shared.isNotEmpty
        ? 'نفس التقنيات: ${shared.take(2).join(' · ')}'
        : sameCity
            ? 'في نفس المدينة: $city'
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
      'works_count': works[id] ?? 0,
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
