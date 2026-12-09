import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/avatar_palette.dart';
import '../../core/utils/storage_urls.dart';
import 'murex_glyphs.dart';

/// A single feed post.
///
/// The card sits above a tinted canvas, carries its own weight in type, keeps
/// one accent, and shows something to look at: an image, a code fragment the
/// author pasted, or a link card. Defensive parsing: any missing field falls
/// back to an empty string instead of crashing.
class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    this.onTap,
    this.onLike,
    this.onComment,
    this.onShare,
    this.isLiked = false,
    this.likeCount = 0,
    this.commentCount = 0,
    this.likedBy = const [],
    this.showFollow = false,
    this.isFollowing = false,
    this.onFollow,
    this.onMore,
    this.onAuthorTap,
    this.isOwnPost = false,
  });

  final Map<String, dynamic> post;
  final VoidCallback? onTap;
  final VoidCallback? onLike;
  final VoidCallback? onComment;
  final VoidCallback? onShare;
  final bool isLiked;
  final int likeCount;
  final int commentCount;
  final List<Map<String, dynamic>> likedBy;

  /// Kept so older call sites compile. Following lives on the profile and on
  /// the people cards, never between the name and the menu.
  final bool showFollow;
  final bool isFollowing;
  final VoidCallback? onFollow;

  final VoidCallback? onMore;
  final VoidCallback? onAuthorTap;
  final bool isOwnPost;

  Map<String, dynamic> get _author {
    final raw = post['profiles'];
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return const {};
  }

  String get _displayName {
    final name = (_author['display_name'] as String?)?.trim() ?? '';
    if (name.isNotEmpty) return name;
    return (_author['username'] as String?)?.trim() ?? '';
  }

  String get _username => (_author['username'] as String?)?.trim() ?? '';

  String get _authorId =>
      (_author['id'] as String?)?.trim() ??
      (post['author_id'] as String?)?.trim() ??
      '';

  String get _avatarUrl =>
      (avatarPublicUrl(_author['avatar_path'] as String?))?.trim() ?? '';

  String get _body => (post['body'] as String?) ?? '';

  String? get _imageUrl {
    final url = postImagePublicUrl(
        (post['image_path'] ?? post['image_url']) as String?);
    return (url == null || url.trim().isEmpty) ? null : url.trim();
  }

  /// Time reads as how long ago, not as a date stamp. Arabic counts in its own
  /// grammar: one, two, a few, then the plain noun.
  String _relativeTime(AppLocalizations l10n) {
    final raw = post['created_at'];
    if (raw is! String) return '';
    final date = DateTime.tryParse(raw)?.toLocal();
    if (date == null) return '';
    final diff = DateTime.now().difference(date);
    if (diff.isNegative || diff.inMinutes < 1) return l10n.t('justNow');
    if (diff.inMinutes < 60) {
      return _ago(l10n, diff.inMinutes, 'minutesAgo', 'دقيقة', 'دقيقتين',
          'دقائق', 'دقيقة');
    }
    if (diff.inHours < 24) {
      return _ago(
          l10n, diff.inHours, 'hoursAgo', 'ساعة', 'ساعتين', 'ساعات', 'ساعة');
    }
    if (diff.inDays < 30) {
      return _ago(l10n, diff.inDays, 'daysAgo', 'يوم', 'يومين', 'أيام', 'يوم');
    }
    return '${date.day}/${date.month}/${date.year}';
  }

  String _ago(AppLocalizations l10n, int n, String key, String one, String two,
      String few, String many) {
    if (!l10n.isArabic) return l10n.t(key).replaceAll('%s', '$n');
    if (n == 1) return 'من $one';
    if (n == 2) return 'من $two';
    if (n <= 10) return 'من $n $few';
    return 'من $n $many';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = avatarColorFor(_authorId);
    final time = _relativeTime(l10n);
    final imageUrl = _imageUrl;
    final likes = likeCount > 0
        ? likeCount
        : ((post['like_count'] as num?)?.toInt() ?? 0);
    final comments = commentCount > 0
        ? commentCount
        : ((post['comment_count'] as num?)?.toInt() ?? 0);
    final cardColor = isDark ? AppColors.darkSurface : Colors.white;
    final segments = _segments(_body);

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 5, 14, 11),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color:
                const Color(0xFF1B2130).withValues(alpha: isDark ? 0.20 : 0.07),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(15, 14, 15, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GestureDetector(
                      onTap: onAuthorTap,
                      child: Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                          image: _avatarUrl.isNotEmpty
                              ? DecorationImage(
                                  image: CachedNetworkImageProvider(_avatarUrl),
                                  fit: BoxFit.cover,
                                )
                              : null,
                        ),
                        child: _avatarUrl.isNotEmpty
                            ? null
                            : Text(
                                avatarInitialFor(_displayName),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GestureDetector(
                        onTap: onAuthorTap,
                        behavior: HitTestBehavior.opaque,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    _displayName,
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.2,
                                      color: Color(0xFF111827),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (isOwnPost) ...[
                                  const SizedBox(width: 6),
                                  // One accent per card: a violet dot, not a pill.
                                  Container(
                                    width: 5,
                                    height: 5,
                                    decoration: const BoxDecoration(
                                      color: AppColors.lightAccent,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    l10n.t('yourPost'),
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.lightAccent,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              [
                                if (_username.isNotEmpty) '@$_username',
                                if (time.isNotEmpty) time,
                              ].join('  ·  '),
                              textDirection: TextDirection.rtl,
                              textAlign: TextAlign.start,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF8A93A8),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: onMore,
                      borderRadius: BorderRadius.circular(20),
                      child: const Padding(
                        padding: EdgeInsets.all(5),
                        child: Icon(
                          Icons.more_horiz_rounded,
                          size: 19,
                          color: Color(0xFF9AA3B7),
                        ),
                      ),
                    ),
                  ],
                ),
                for (final segment in segments) ...[
                  const SizedBox(height: 11),
                  if (segment.code != null)
                    _CodeFragment(lang: segment.lang, code: segment.code!)
                  else if (segment.link != null)
                    _LinkCard(url: segment.link!)
                  else
                    Text(
                      segment.text!.trim(),
                      style: const TextStyle(
                        fontSize: 15.5,
                        height: 1.45,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.1,
                        color: Color(0xFF1B2130),
                      ),
                    ),
                ],
                if (imageUrl != null) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: AspectRatio(
                      aspectRatio: 16 / 10,
                      child: CachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        placeholder: (context, url) => Container(
                          color: isDark
                              ? AppColors.darkChipTint
                              : const Color(0xFFF1F3F9),
                        ),
                        errorWidget: (context, url, error) => Container(
                          color: isDark
                              ? AppColors.darkChipTint
                              : const Color(0xFFF1F3F9),
                          alignment: Alignment.center,
                          child: const Icon(Icons.image_not_supported_outlined,
                              size: 22, color: Color(0xFF8A93A8)),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: _PostAction(
                        glyph: MurexGlyph.like(
                          color: isLiked
                              ? AppColors.lightAccent
                              : const Color(0xFF6E7891),
                          filled: isLiked,
                        ),
                        count: likes,
                        active: isLiked,
                        onTap: onLike,
                        popOnActivate: true,
                      ),
                    ),
                    Expanded(
                      child: _PostAction(
                        glyph: const MurexGlyph.comment(
                          color: Color(0xFF6E7891),
                        ),
                        count: comments,
                        onTap: onComment ?? onTap,
                      ),
                    ),
                    Expanded(
                      child: _PostAction(
                        glyph: const MurexGlyph.share(
                          color: Color(0xFF6E7891),
                        ),
                        label: l10n.t('share'),
                        onTap: onShare ?? onTap,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The body split into prose, pasted code and bare links, so a developer's
/// post carries something to look at instead of a wall of text.
class _Segment {
  _Segment.text(this.text)
      : code = null,
        lang = null,
        link = null;
  _Segment.code(this.lang, this.code)
      : text = null,
        link = null;
  _Segment.link(this.link)
      : text = null,
        code = null,
        lang = null;

  final String? text;
  final String? code;
  final String? lang;
  final String? link;
}

final _fence = RegExp(r'```(\w*)\r?\n?([\s\S]*?)```');
final _bareUrl = RegExp(r'^https?://\S+$');

/// Text that contains a link is split so the link can be a card of its own.
void _pushText(List<_Segment> out, String text) {
  if (_bareUrl.hasMatch(text)) {
    out.add(_Segment.link(text));
    return;
  }
  var rest = text;
  while (true) {
    final match = _inlineUrl.firstMatch(rest);
    if (match == null) break;
    final before = rest.substring(0, match.start).trim();
    if (before.isNotEmpty) out.add(_Segment.text(before));
    out.add(_Segment.link(match.group(0)!));
    rest = rest.substring(match.end).trim();
  }
  if (rest.isNotEmpty) out.add(_Segment.text(rest));
}

final _inlineUrl = RegExp(r'https?://[^\s]+');

List<_Segment> _segments(String body) {
  if (body.trim().isEmpty) return const [];
  final out = <_Segment>[];
  var index = 0;
  for (final match in _fence.allMatches(body)) {
    if (match.start > index) {
      final before = body.substring(index, match.start).trim();
      if (before.isNotEmpty) _pushText(out, before);
    }
    out.add(_Segment.code(match.group(1) ?? '', match.group(2) ?? ''));
    index = match.end;
  }
  if (index < body.length) {
    final rest = body.substring(index).trim();
    if (rest.isNotEmpty) _pushText(out, rest);
  }
  return out;
}

/// A pasted fragment, set the way an editor shows it: dark surface, a language
/// label, monospaced lines.
class _CodeFragment extends StatelessWidget {
  const _CodeFragment({required this.lang, required this.code});

  final String? lang;
  final String code;

  @override
  Widget build(BuildContext context) {
    final lines = code.trim().split('\n');
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Row(
              children: [
                for (final dot in const [
                  Color(0xFFFF5F57),
                  Color(0xFFFEBC2E),
                  Color(0xFF28C840),
                ])
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 5),
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration:
                          BoxDecoration(color: dot, shape: BoxShape.circle),
                    ),
                  ),
                const Spacer(),
                if ((lang ?? '').isNotEmpty)
                  Text(
                    lang!.toUpperCase(),
                    style: const TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: Color(0xFF7C89A8),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final line in lines.take(14))
                  Text(
                    line.isEmpty ? ' ' : line,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.left,
                    // A long line wraps inside the block. Cut off at the card's
                    // edge it reads as a broken post, not as code.
                    softWrap: true,
                    style: const TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 10.5,
                      height: 1.65,
                      color: Color(0xFFD7DEF0),
                    ),
                  ),
                if (lines.length > 14)
                  const Text(
                    '…',
                    textAlign: TextAlign.left,
                    style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontSize: 11,
                        color: Color(0xFF7C89A8)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A bare link becomes a card instead of a naked URL.
class _LinkCard extends StatelessWidget {
  const _LinkCard({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(url);
    final host = (uri?.host ?? url).replaceFirst('www.', '');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F7FC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE6EAF4)),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(9),
            ),
            alignment: Alignment.center,
            child: const Icon(Icons.link_rounded,
                size: 16, color: Color(0xFF5B6478)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  host,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1B2130),
                  ),
                ),
                Text(
                  uri?.path.isNotEmpty == true ? uri!.path : url,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.start,
                  style:
                      const TextStyle(fontSize: 10.5, color: Color(0xFF8A93A8)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One of the three equal targets under a post: it reacts on press, and the
/// count slides to its new value instead of snapping.
class _PostAction extends StatelessWidget {
  const _PostAction({
    required this.glyph,
    this.count,
    this.label,
    this.onTap,
    this.active = false,
    this.popOnActivate = false,
  });

  final Widget glyph;
  final int? count;
  final String? label;
  final VoidCallback? onTap;
  final bool active;
  final bool popOnActivate;

  @override
  Widget build(BuildContext context) {
    final fg = active ? AppColors.lightAccent : const Color(0xFF5B6478);
    final text = label ?? (count == null ? '' : '$count');
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: active && popOnActivate ? 1.14 : 1,
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutBack,
                child: glyph,
              ),
              if (text.isNotEmpty) ...[
                const SizedBox(width: 5),
                Flexible(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SizeTransition(
                        sizeFactor: animation,
                        axis: Axis.horizontal,
                        child: child,
                      ),
                    ),
                    child: Text(
                      text,
                      key: ValueKey<String>(text),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: fg,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
    );
  }
}
