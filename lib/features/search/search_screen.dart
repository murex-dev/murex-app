import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../shared/widgets/feature_page.dart';
import '../../shared/widgets/role_badge.dart';

/// Search: people first, because the network is people. The role badge leads
/// every person result so a designer and a developer never look the same.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  bool _searching = false;
  String _query = '';
  List<Map<String, dynamic>> _people = const [];
  List<Map<String, dynamic>> _posts = const [];

  SupabaseClient? get _db {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _run(String raw) async {
    final query = raw.trim();
    if (query.isEmpty) {
      setState(() {
        _query = '';
        _people = const [];
        _posts = const [];
        _searching = false;
      });
      return;
    }
    final db = _db;
    if (db == null) return;
    setState(() {
      _query = query;
      _searching = true;
    });
    try {
      List<Map<String, dynamic>> people;
      try {
        final rows = await db.rpc(
          'search_profiles',
          params: {'q': query, 'lim': 20},
        );
        people = (rows as List).cast<Map<String, dynamic>>();
      } catch (_) {
        // Before the migration runs there is no search function; a plain
        // profile query still answers the same question.
        final rows = await db
            .from('profiles')
            .select('*')
            .or('username.ilike.%$query%,display_name.ilike.%$query%')
            .limit(20);
        people = (rows as List).cast<Map<String, dynamic>>();
      }
      final posts = await db
          .from('posts')
          .select('id, body, created_at, kind, author_id, '
              'profiles!posts_author_id_fkey(username, display_name, avatar_path)')
          .ilike('body', '%$query%')
          .filter('deleted_at', 'is', null)
          .order('created_at', ascending: false)
          .limit(12);
      if (!mounted || _query != query) return;
      setState(() {
        _people = people;
        _posts = (posts as List).cast<Map<String, dynamic>>();
        _searching = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final empty = _query.isEmpty;
    final nothing = !empty && !_searching && _people.isEmpty && _posts.isEmpty;

    return FeaturePage(
      onBack: () => context.pop(),
      kicker: tr(context, 'البحث', 'Search'),
      title: tr(context, 'دوّر في الشبكة', 'Search the network'),
      subtitle: tr(
        context,
        'بالاسم أو اليوزر أو المهارة. الناس الأول، بعدين اللي كتبوه.',
        'By name, username or skill. People first, then what they wrote.',
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              controller: _controller,
              autofocus: false,
              textInputAction: TextInputAction.search,
              onChanged: (value) {
                // Debounced by the keyboard's own cadence; a query shorter
                // than two characters is not worth a round trip.
                if (value.trim().length < 2) {
                  _run('');
                  return;
                }
                _run(value);
              },
              decoration: InputDecoration(
                hintText: tr(context, 'اسم، @يوزر، أو مهارة',
                    'Name, @username or skill'),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _controller.clear();
                          _run('');
                        },
                      ),
                filled: true,
                fillColor: cs.surfaceContainerHighest,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
        ),
        if (_searching)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
        if (empty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 26, 20, 0),
              child: SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(context, 'ابدأ بالاسم', 'Start with a name'),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      tr(
                        context,
                        'النتيجة بتوريك دور كل واحد جنب اسمه: مطوّر، مصمم، أو الاتنين.',
                        'Every result carries the person’s role next to their '
                            'name: developer, designer, or both.',
                      ),
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.6,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (nothing)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 26, 20, 0),
              child: SurfaceCard(
                child: Text(
                  tr(
                    context,
                    'مفيش نتيجة لـ «$_query». جرّب اليوزر من غير @، أو اسم مهارة زي Flutter.',
                    'Nothing for “$_query”. Try the username without @, or a '
                        'skill like Flutter.',
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.6,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        if (_people.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: SectionHead(
              tr(context, 'أشخاص', 'People'),
              trailing: Text(
                '${_people.length}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SurfaceCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    for (var i = 0; i < _people.length; i++) ...[
                      if (i > 0) const Hairline(indent: 62),
                      _PersonRow(person: _people[i]),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
        if (_posts.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: SectionHead(tr(context, 'من اللي كتبوه', 'From what they wrote')),
          ),
          SliverList.separated(
            itemCount: _posts.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _PostResult(post: _posts[index]),
            ),
          ),
        ],
      ],
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.person});

  final Map<String, dynamic> person;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final name = (person['display_name'] as String?) ?? '';
    final username = (person['username'] as String?) ?? '';
    return InkWell(
      onTap: () => context.push('/user/${person['id']}'),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),
        child: Row(
          children: [
            PersonAvatar(
              id: person['id'] as String?,
              path: person['avatar_path'] as String?,
              name: name,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      RoleBadge(
                        accountType: person['account_type'] as String?,
                        specialty: person['specialty'] as String?,
                        verified: person['verification_status'] == 'approved',
                        compact: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '@$username',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_left_rounded,
              size: 20,
              color: cs.outlineVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _PostResult extends StatelessWidget {
  const _PostResult({required this.post});

  final Map<String, dynamic> post;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final author = post['profiles'];
    final name = author is Map
        ? ((author['display_name'] as String?) ??
            (author['username'] as String?) ??
            '')
        : '';
    return SurfaceCard(
      onTap: () => context.push('/post/${post['id']}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          _Body(body: (post['body'] as String?) ?? ''),
        ],
      ),
    );
  }
}


/// Post bodies can carry fenced code. Printing the fence marks themselves is
/// what makes a result look like raw text, so the fence becomes a block.
class _Body extends StatelessWidget {
  const _Body({required this.body});

  final String body;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final parts = body.split('```');
    if (parts.length == 1) {
      return Text(
        body,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 13, height: 1.6, color: cs.onSurfaceVariant),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < parts.length; i++)
          if (parts[i].trim().isNotEmpty)
            if (i.isOdd)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 6, bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  parts[i].trim(),
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.left,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 11.5,
                    height: 1.5,
                    color: cs.onSurface,
                  ),
                ),
              )
            else
              Text(
                parts[i].trim(),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.6,
                  color: cs.onSurfaceVariant,
                ),
              ),
      ],
    );
  }
}
