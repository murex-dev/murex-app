import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/supabase_client.dart';

/// The numbers a profile proves itself with, per role.
///
/// A rating only exists because somebody else gave it, and a project count
/// only exists because work was finished, so the two sides of the market do
/// not carry the same numbers. Each value is null when there is no history
/// behind it: a zero reads as failure, so the tile shows "لسه" and the one
/// thing that fills it instead.
class ProfileMetrics {
  const ProfileMetrics({
    this.rating,
    this.ratingCount = 0,
    this.completedProjects = 0,
    this.projectsPosted = 0,
    this.programmersWorkedWith = 0,
    this.completionPercent,
  });

  /// Average out of five, or null when nobody has rated this person yet.
  final double? rating;
  final int ratingCount;

  /// Work this programmer finished for someone.
  final int completedProjects;

  /// Opportunities and jobs this owner published.
  final int projectsPosted;

  /// Different programmers this owner has actually worked with.
  final int programmersWorkedWith;

  /// Completed out of everything that was accepted, or null with no history.
  final int? completionPercent;

  bool get hasRating => ratingCount > 0;
}

final profileMetricsProvider = FutureProvider<ProfileMetrics>((ref) async {
  final userId = SupabaseService.currentUserId;
  if (userId == null) return const ProfileMetrics();
  try {
    final reviews = await SupabaseService.client
        .from('reviews')
        .select('rating')
        .eq('reviewee_id', userId);
    final ratings = [
      for (final row in (reviews as List))
        if ((row as Map)['rating'] is num) (row['rating'] as num).toDouble()
    ];
    final average = ratings.isEmpty
        ? null
        : ratings.reduce((a, b) => a + b) / ratings.length;

    final work = await SupabaseService.client
        .from('work_requests')
        .select('status, provider_id, client_id')
        .or('provider_id.eq.$userId,client_id.eq.$userId');
    final rows = [for (final row in (work as List)) Map<String, dynamic>.from(row as Map)];
    final completed = rows.where((r) => r['status'] == 'completed').toList();
    final settled = rows
        .where((r) =>
            r['status'] == 'completed' || r['status'] == 'cancelled')
        .toList();

    var posted = 0;
    try {
      final jobs = await SupabaseService.client
          .from('jobs')
          .select('id')
          .eq('owner_id', userId);
      posted += (jobs as List).length;
    } catch (_) {}
    try {
      final opps = await SupabaseService.client
          .from('opportunities')
          .select('id')
          .eq('owner_id', userId);
      posted += (opps as List).length;
    } catch (_) {}

    final partners = <String>{
      for (final r in completed)
        if (r['provider_id'] != userId && r['provider_id'] != null)
          '${r['provider_id']}'
        else if (r['client_id'] != null) '${r['client_id']}'
    }..remove(userId);

    return ProfileMetrics(
      rating: average,
      ratingCount: ratings.length,
      completedProjects:
          completed.where((r) => r['provider_id'] == userId).length,
      projectsPosted: posted,
      programmersWorkedWith: partners.length,
      completionPercent:
          settled.isEmpty ? null : ((completed.length / settled.length) * 100).round(),
    );
  } catch (_) {
    return const ProfileMetrics();
  }
});
