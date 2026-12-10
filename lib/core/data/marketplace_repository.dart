import 'package:supabase_flutter/supabase_flutter.dart';

/// A write that did not land, carrying the line the screen can show.
///
/// The screens catch this and keep the sheet open with the reason on it, so a
/// person never reads "sent" for a row that is not in the database.
class MarketplaceError implements Exception {
  const MarketplaceError(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The three writes that make the market real: a proposal on an opportunity,
/// a direct request for work, and a project that lives in the database instead
/// of only on the phone.
///
/// Every method here returns the row the database gave back, or throws. None of
/// them reports success by itself, so a screen can only say "sent" after a row
/// exists.
class MarketplaceRepository {
  const MarketplaceRepository();

  /// The signed-in id, or null when there is no session. The client is read
  /// behind a guard because a screen can be built before the backend is up,
  /// and a write that cannot name a person is a sentence, not a crash.
  String? get _me {
    try {
      return Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  /// One person's proposal on one opportunity. The unique index on
  /// (opportunity_id, talent_id) is the rule that stops the same person
  /// filling a client's list twice, so a duplicate is a sentence, not a bug.
  Future<Map<String, dynamic>> sendProposal({
    required String opportunityId,
    required int budget,
    String note = '',
  }) async {
    final me = _me;
    if (me == null) {
      throw const MarketplaceError('محتاج تسجل دخول الأول عشان تبعت عرض.');
    }
    if (opportunityId.isEmpty) {
      throw const MarketplaceError('الفرصة دي مش موجودة في الداتابيز.');
    }
    try {
      final row = await Supabase.instance.client
          .from('opportunity_proposals')
          .insert({
            'opportunity_id': opportunityId,
            'talent_id': me,
            'proposed_budget': budget,
            'cover_letter': note.trim().isEmpty ? null : note.trim(),
          })
          .select('id, status')
          .single();
      return Map<String, dynamic>.from(row as Map);
    } on PostgrestException catch (e) {
      throw MarketplaceError(_proposalMessage(e));
    } catch (_) {
      throw const MarketplaceError('العرض مابعتش. اتأكد من النت وجرب تاني.');
    }
  }

  String _proposalMessage(PostgrestException e) {
    if (e.code == '23505') {
      return 'انت باعت عرض على الفرصة دي قبل كده، وصاحب الشغل شايفه.';
    }
    if (e.code == '42501') {
      return 'مش مسموح تبعت عرض على الفرصة دي.';
    }
    if (e.code == '23503') {
      return 'الفرصة دي اتشالت قبل ما العرض يتبعت.';
    }
    return 'العرض مابعتش. اتأكد من النت وجرب تاني.';
  }

  /// A client asking one person to do a piece of work. `work_requests` is the
  /// table the counters on both profiles already read, so writing here is what
  /// makes "اطلب شغل" mean something.
  Future<Map<String, dynamic>> requestWork({
    required String talentId,
    required String title,
    String details = '',
    int? budget,
  }) async {
    final me = _me;
    if (me == null) {
      throw const MarketplaceError('محتاج تسجل دخول الأول عشان تطلب شغل.');
    }
    if (talentId.isEmpty) {
      throw const MarketplaceError('مش عارفين تبعت الطلب لمين.');
    }
    if (talentId == me) {
      throw const MarketplaceError('مش ممكن تطلب شغل من نفسك.');
    }
    try {
      final row = await Supabase.instance.client
          .from('work_requests')
          .insert({
            'client_id': me,
            'talent_id': talentId,
            'title': title.trim(),
            'details': details.trim().isEmpty ? null : details.trim(),
            'agreed_budget': budget,
          })
          .select('id, status')
          .single();
      return Map<String, dynamic>.from(row as Map);
    } on PostgrestException catch (e) {
      if (e.code == '23514') {
        throw const MarketplaceError('اسم الشغل لازم يكون من 4 لـ 140 حرف.');
      }
      if (e.code == '23503') {
        throw const MarketplaceError(
            'الشخص ده حساب تجريبي، مفيش حساب حقيقي يوصله الطلب.');
      }
      if (e.code == '42501') {
        throw const MarketplaceError('مش مسموح تبعت الطلب ده.');
      }
      throw const MarketplaceError('الطلب مابعتش. اتأكد من النت وجرب تاني.');
    } catch (_) {
      throw const MarketplaceError('الطلب مابعتش. اتأكد من النت وجرب تاني.');
    }
  }

  /// A portfolio project written to the `projects` table. The link is only sent
  /// when it is a real https address, because the column checks for one and a
  /// failed insert would lose the project instead of the link.
  Future<Map<String, dynamic>> addProject({
    required String name,
    String description = '',
    String link = '',
  }) async {
    final me = _me;
    if (me == null) {
      throw const MarketplaceError('محتاج تسجل دخول الأول.');
    }
    final url = link.trim();
    try {
      final row = await Supabase.instance.client
          .from('projects')
          .insert({
            'owner_id': me,
            'name': name.trim(),
            'description': description.trim().isEmpty ? null : description.trim(),
            'project_url': url.startsWith('https://') ? url : null,
            'status': 'completed',
          })
          .select('id, name')
          .single();
      return Map<String, dynamic>.from(row as Map);
    } on PostgrestException catch (e) {
      if (e.code == '42501') {
        throw const MarketplaceError('مش مسموح تحفظ المشروع ده.');
      }
      throw const MarketplaceError('المشروع اتحفظ على الجهاز بس، مش على السيرفر.');
    } catch (_) {
      throw const MarketplaceError('المشروع اتحفظ على الجهاز بس، مش على السيرفر.');
    }
  }

  /// The projects the database already holds for one person, so a portfolio
  /// that came back on a new phone still shows the work.
  Future<List<Map<String, dynamic>>> projectsOf(String userId) async {
    if (userId.isEmpty) return const [];
    try {
      final rows = await Supabase.instance.client
          .from('projects')
          .select('id, name, description, technologies, status')
          .eq('owner_id', userId)
          .filter('deleted_at', 'is', null)
          .order('created_at', ascending: false)
          .limit(20);
      return (rows as List).cast<Map<String, dynamic>>();
    } catch (_) {
      return const [];
    }
  }

  /// The opportunities this client posted, each with how many people applied.
  /// An empty list is a real answer: nothing is published under their name yet.
  Future<List<Map<String, dynamic>>> myOpportunities() async {
    final me = _me;
    if (me == null) return const [];
    try {
      final rows = await Supabase.instance.client
          .from('opportunities')
          .select('id, title, description, budget_min, budget_max, '
              'duration_days, status, created_at, opportunity_proposals(id)')
          .eq('client_id', me)
          .order('created_at', ascending: false)
          .limit(30);
      return (rows as List).cast<Map<String, dynamic>>();
    } catch (_) {
      return const [];
    }
  }

  /// Who applied to one of my opportunities. The policy on the table already
  /// lets the owner read these and nobody else.
  Future<List<Map<String, dynamic>>> proposalsOn(String opportunityId) async {
    if (opportunityId.isEmpty) return const [];
    final rows = await Supabase.instance.client
        .from('opportunity_proposals')
        .select('id, proposed_budget, cover_letter, status, created_at, '
            'profiles!opportunity_proposals_talent_id_fkey'
            '(display_name, username)')
        .eq('opportunity_id', opportunityId)
        .order('created_at', ascending: false);
    return (rows as List).cast<Map<String, dynamic>>();
  }
}
