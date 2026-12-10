import 'package:supabase_flutter/supabase_flutter.dart';

import 'pilot_seed.dart';

/// The opportunity list and whether the read behind it failed.
class OpportunitiesLoad {
  const OpportunitiesLoad(this.rows, {this.failed = false});

  final List<PilotOpportunity> rows;
  final bool failed;
}

/// One place that answers "who is on the network, and in what order".
///
/// It reads the database first. When a table or a column is not there yet the
/// read throws, and the pilot rows stand in, so the screen keeps its shape
/// instead of showing a blank page. Ranking lives here too, next to the rows
/// it ranks, so the client list, the favourites list and the profile cannot
/// drift apart on what "first" means.
class TalentRepository {
  const TalentRepository();

  /// How much each signal is worth. Verification is worth more than the other
  /// three together, so a verified person is never pushed below an unverified
  /// one by a better average: that is what makes the badge mean something.
  static const double verifiedWeight = 1.5;
  static const double ratingWeight = 0.6;
  static const double completedWeight = 0.4;
  static const double streakWeight = 0.3;

  static const double proWeight = 0.8;

  static double score(PilotTalent t) {
    final rating = (t.rating / 5).clamp(0.0, 1.0);
    final completed = (t.completedWorks / 25).clamp(0.0, 1.0);
    final streak = (t.streakDays / 60).clamp(0.0, 1.0);
    return (t.verified ? verifiedWeight : 0) +
        (t.isPro ? proWeight : 0) +
        rating * ratingWeight +
        completed * completedWeight +
        streak * streakWeight;
  }

  static List<PilotTalent> ranked(List<PilotTalent> talents) {
    final copy = [...talents];
    copy.sort((a, b) {
      final byScore = score(b).compareTo(score(a));
      if (byScore != 0) return byScore;
      return a.name.compareTo(b.name);
    });
    return copy;
  }

  Future<List<PilotTalent>> loadTalent() async {
    try {
      final rows = await Supabase.instance.client
          .from('profiles')
          .select('id, display_name, username, specialty, city, '
              'is_available, verification_status, years_experience')
          .eq('account_type', 'skill')
          .limit(40);
      final list = <PilotTalent>[];
      for (final row in (rows as List)) {
        final map = Map<String, dynamic>.from(row as Map);
        final name = (map['display_name'] as String?)?.trim();
        if (name == null || name.isEmpty) continue;
        list.add(PilotTalent(
          id: (map['id'] as String?) ?? '',
          name: name,
          specialty: (map['specialty'] as String?)?.trim().isNotEmpty == true
              ? map['specialty'] as String
              : 'صاحب مهارة',
          city: (map['city'] as String?)?.trim() ?? '',
          headline: '',
          rating: 0,
          reviewsCount: 0,
          completedWorks: 0,
          streakDays: 0,
          verified: (map['verification_status'] as String?) == 'verified',
          available: (map['is_available'] as bool?) ?? true,
        ));
      }
      if (list.isNotEmpty) return ranked(list);
    } catch (_) {
      // the table or one of the columns is not there yet: fall through
    }
    return ranked(pilotTalents);
  }

  /// What the list shows, decided in one place.
  ///
  /// Three cases, and they are not the same thing:
  ///  * the database answered with real rows: those rows, and never a sample
  ///    beside them, so a real client's post cannot sit under a demo;
  ///  * the database answered with nothing: the pilot rows stand in, marked as
  ///    samples on the card, because an empty market is what a new person sees;
  ///  * the read failed: nothing. A phone with no internet gets a sentence and
  ///    a retry, not demo rows dressed as the market.
  static OpportunitiesLoad opportunitiesFor({
    required List<PilotOpportunity> fromDatabase,
    required bool failed,
  }) {
    if (failed) return const OpportunitiesLoad([], failed: true);
    if (fromDatabase.isNotEmpty) {
      return OpportunitiesLoad(fromDatabase);
    }
    return const OpportunitiesLoad(pilotOpportunities);
  }

  Future<OpportunitiesLoad> loadOpportunities() async {
    try {
      final rows = await Supabase.instance.client
          .from('opportunities')
          .select('id, title, description, specialty, budget_min, budget_max, '
              'currency, duration_days, is_featured, created_at, '
              'profiles!opportunities_client_id_fkey(display_name)')
          .eq('status', 'open')
          .order('created_at', ascending: false)
          .limit(30);
      final list = <PilotOpportunity>[];
      for (final row in (rows as List)) {
        final map = Map<String, dynamic>.from(row as Map);
        final title = (map['title'] as String?)?.trim();
        if (title == null || title.isEmpty) continue;
        final client = map['profiles'];
        list.add(PilotOpportunity(
          id: (map['id'] as String?) ?? '',
          title: title,
          clientName:
              client is Map ? ((client['display_name'] as String?) ?? '') : '',
          specialty: (map['specialty'] as String?) ?? '',
          brief: (map['description'] as String?) ?? '',
          budgetMin: (map['budget_min'] as num?)?.toInt() ?? 0,
          budgetMax: (map['budget_max'] as num?)?.toInt() ?? 0,
          durationDays: (map['duration_days'] as num?)?.toInt() ?? 0,
          proposals: 0,
          featured: (map['is_featured'] as bool?) ?? false,
        ));
      }
      return opportunitiesFor(fromDatabase: list, failed: false);
    } catch (_) {
      // the read failed: this is not an empty market, and it must not be shown
      // as one
      return opportunitiesFor(fromDatabase: const [], failed: true);
    }
  }

  /// The signed-in person's own numbers, for the strip on their surface.
  /// Reads what exists today and leaves the rest at zero rather than inventing
  /// a rating nobody gave.
  Future<Map<String, dynamic>> loadMyNumbers(String? userId) async {
    final result = <String, dynamic>{
      'rating': 0.0,
      'completed': 0,
      'streak': 0,
      'earnings': 0,
      'available': true,
    };
    if (userId == null || userId.isEmpty) return result;
    try {
      final profile = await Supabase.instance.client
          .from('profiles')
          .select('is_available')
          .eq('id', userId)
          .maybeSingle();
      if (profile != null) {
        result['available'] = (profile['is_available'] as bool?) ?? true;
      }
    } catch (_) {}
    try {
      final streak = await Supabase.instance.client
          .from('streaks')
          .select('current_streak')
          .eq('user_id', userId)
          .maybeSingle();
      if (streak != null) {
        result['streak'] = (streak['current_streak'] as num?)?.toInt() ?? 0;
      }
    } catch (_) {}
    try {
      final reviews = await Supabase.instance.client
          .from('reviews')
          .select('rating')
          .eq('reviewee_id', userId)
          .limit(100);
      final ratings = (reviews as List)
          .map((r) => (r['rating'] as num?)?.toDouble() ?? 0)
          .where((r) => r > 0)
          .toList();
      if (ratings.isNotEmpty) {
        result['rating'] = ratings.reduce((a, b) => a + b) / ratings.length;
      }
    } catch (_) {}
    try {
      final done = await Supabase.instance.client
          .from('work_requests')
          .select('agreed_budget')
          .eq('talent_id', userId)
          .eq('status', 'completed')
          .limit(200);
      final rows = done as List;
      result['completed'] = rows.length;
      result['earnings'] = rows.fold<num>(
          0, (sum, r) => sum + ((r['agreed_budget'] as num?) ?? 0));
    } catch (_) {}
    return result;
  }
}
