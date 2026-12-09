import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/storage_urls.dart';

/// One project, as the profile shows it: a cover, the name, where it stands and
/// the two technologies that matter. Shared so the portfolio grid and the
/// onboarding preview of that grid cannot drift apart.
class ProjectCard extends StatelessWidget {
  const ProjectCard({super.key, required this.project});

  final Map<String, dynamic> project;

  @override
  Widget build(BuildContext context) {
    final name = (project['name'] as String?)?.trim() ?? '';
    final status = (project['status'] as String?) ?? 'idea';
    final technologies =
        (project['technologies'] as List?)?.cast<String>() ?? const [];
    final cover = projectImagePublicUrl(project['cover_path'] as String?);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.lightTintBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // the cover takes what the text leaves, so a phone with large text
          // shortens the image instead of overflowing the tile
          Expanded(
            child: SizedBox(
              width: double.infinity,
              child: cover == null
                ? Container(
                    decoration:
                        const BoxDecoration(gradient: AppColors.brandGradient),
                    alignment: Alignment.center,
                    child: Text(
                      name.isNotEmpty ? name.characters.first : '؟',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  )
                  : CachedNetworkImage(imageUrl: cover, fit: BoxFit.cover),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  projectStatusLabel(status),
                  style: const TextStyle(
                      fontSize: 10.5, color: AppColors.lightAccent),
                ),
                if (technologies.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (final tech in technologies.take(2))
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.lightTint,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            tech,
                            style: const TextStyle(
                                fontSize: 9.5, color: Color(0xFF5B6478)),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String projectStatusLabel(String status) {
  switch (status) {
    case 'in_progress':
      return 'شغال عليه';
    case 'completed':
      return 'خلص';
    case 'paused':
      return 'متوقف';
    default:
      return 'فكرة';
  }
}
