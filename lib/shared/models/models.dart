import '../../core/constants/app_constants.dart';
import '../../core/utils/storage_urls.dart';

// Data models (lib/shared/models). Plain Dart — no codegen.
// These mirror the NEW Supabase `profiles` / `posts` / `stories` tables
// (spec §23). The app reads them with defensive parsing: any missing or
// unexpected field falls back to a safe default instead of crashing.

/// A public user profile (never contains email or other private data).
class Profile {
  final String id;
  final String username;
  final String displayName;
  final String? bio;
  final String? avatarPath;
  final String? avatarUrl;
  final String? country;
  final List<String> skills;
  final String? currentLearning;
  final String? githubUrl;
  final String? portfolioUrl;
  final DateTime? createdAt;

  const Profile({
    required this.id,
    required this.username,
    required this.displayName,
    this.bio,
    this.avatarPath,
    this.avatarUrl,
    this.country,
    this.skills = const [],
    this.currentLearning,
    this.githubUrl,
    this.portfolioUrl,
    this.createdAt,
  });

  factory Profile.fromMap(Map<String, dynamic> map) {
    final rawSkills = map['skills'];
    // avatar_path is what the schema stores; avatar_url is only kept so rows
    // written by an older build still render.
    final rawAvatar = (map['avatar_path'] ?? map['avatar_url']) as String?;
    return Profile(
      id: (map['id'] as String?) ?? '',
      username: (map['username'] as String?) ?? '',
      displayName: (map['display_name'] as String?) ??
          (map['username'] as String?) ??
          '',
      bio: map['bio'] as String?,
      avatarPath: rawAvatar,
      avatarUrl: avatarPublicUrl(rawAvatar),
      country: map['country'] as String?,
      skills: rawSkills is List
          ? rawSkills.map((e) => e.toString()).toList()
          : const [],
      currentLearning: map['current_learning'] as String?,
      githubUrl: map['github_url'] as String?,
      portfolioUrl: map['portfolio_url'] as String?,
      createdAt: map['created_at'] == null
          ? null
          : DateTime.tryParse(map['created_at'].toString()),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'username': username,
        'display_name': displayName,
        'bio': bio,
        'avatar_path': avatarPath,
        'country': country,
        'skills': skills,
        'current_learning': currentLearning,
        'github_url': githubUrl,
        'portfolio_url': portfolioUrl,
      };

  String get displayInitial =>
      displayName.isNotEmpty ? displayName[0].toUpperCase() : '?';
}

/// A feed post with its author (joined `profiles` row).
class Post {
  final String id;
  final String authorId;
  final String postType; // text | image | achievement | project_update | question | poll
  final String title;
  final String body;
  final String? imagePath;
  final String? imageUrl;
  final String? code;
  final String? codeLang;
  final String? linkUrl;
  final String? projectId;
  final Map<String, dynamic>? pollOptions;
  final List<String> tags;
  final int likesCount;
  final int commentsCount;
  final DateTime? createdAt;
  final Profile? author;

  const Post({
    required this.id,
    required this.authorId,
    required this.postType,
    required this.title,
    required this.body,
    this.imagePath,
    this.imageUrl,
    this.code,
    this.codeLang,
    this.linkUrl,
    this.projectId,
    this.pollOptions,
    this.tags = const [],
    this.likesCount = 0,
    this.commentsCount = 0,
    this.createdAt,
    this.author,
  });

  factory Post.fromMap(Map<String, dynamic> map) {
    final rawAuthor = map['profiles'];
    final rawTags = map['tags'];
    return Post(
      id: (map['id'] as String?) ?? '',
      authorId: (map['author_id'] as String?) ?? '',
      postType: (map['kind'] as String?) ?? (map['post_type'] as String?) ?? 'text',
      title: (map['title'] as String?) ?? '',
      body: (map['body'] as String?) ?? '',
      imagePath: (map['image_path'] ?? map['image_url']) as String?,
      imageUrl: postImagePublicUrl(
          (map['image_path'] ?? map['image_url']) as String?),
      code: map['code'] as String?,
      codeLang: map['code_lang'] as String?,
      linkUrl: map['link_url'] as String?,
      projectId: map['project_id'] as String?,
      pollOptions: map['poll_options'] is Map<String, dynamic>
          ? map['poll_options'] as Map<String, dynamic>
          : null,
      tags: rawTags is List
          ? rawTags.map((e) => e.toString()).toList()
          : const [],
      likesCount: (map['likes_count'] as num?)?.toInt() ?? 0,
      commentsCount: (map['comments_count'] as num?)?.toInt() ?? 0,
      createdAt: map['created_at'] == null
          ? null
          : DateTime.tryParse(map['created_at'].toString()),
      author: rawAuthor is Map<String, dynamic>
          ? Profile.fromMap(rawAuthor)
          : null,
    );
  }
}

/// A 24-hour story (spec §11). Video is NOT supported in v1.
class Story {
  final String id;
  final String authorId;
  final String? text;
  final String? imagePath;
  final String? imageUrl;
  final String? projectId;
  final String? projectUrl;
  final DateTime? expiresAt;
  final DateTime? createdAt;
  final Profile? author;
  final bool viewed;

  const Story({
    required this.id,
    required this.authorId,
    this.text,
    this.imagePath,
    this.imageUrl,
    this.projectId,
    this.projectUrl,
    this.expiresAt,
    this.createdAt,
    this.author,
    this.viewed = false,
  });

  factory Story.fromMap(Map<String, dynamic> map) {
    final rawAuthor = map['profiles'];
    return Story(
      id: (map['id'] as String?) ?? '',
      authorId: (map['author_id'] as String?) ?? '',
      text: (map['body'] ?? map['text']) as String?,
      imagePath: (map['image_path'] ?? map['image_url']) as String?,
      // TODO(stories): the bucket is private, so the viewer must sign this
      // path (see storyImageUrl). Until it does, keep the old public URL.
      imageUrl: publicStorageUrl(AppConstants.storiesBucket,
          (map['image_path'] ?? map['image_url']) as String?),
      projectId: map['project_id'] as String?,
      projectUrl: map['project_url'] as String?,
      expiresAt: map['expires_at'] == null
          ? null
          : DateTime.tryParse(map['expires_at'].toString()),
      createdAt: map['created_at'] == null
          ? null
          : DateTime.tryParse(map['created_at'].toString()),
      author: rawAuthor is Map<String, dynamic>
          ? Profile.fromMap(rawAuthor)
          : null,
    );
  }

  bool get isExpired =>
      expiresAt != null && expiresAt!.isBefore(DateTime.now());
}
