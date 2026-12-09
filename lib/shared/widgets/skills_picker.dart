import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Skills as a searchable picker rather than a comma-separated sentence.
///
/// Typing filters a curated list; a pick becomes a chip that can be removed
/// with one tap; anything the list does not have can still be added by typing
/// it, so nobody is locked out of naming their own work. The cap keeps the
/// profile readable and keeps the ranking honest: eight real skills say more
/// than thirty.
class SkillsPicker extends StatefulWidget {
  const SkillsPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.max = 8,
    this.label = 'المهارات',
    this.hint = 'دوّر على مهارة',
  });

  final List<String> value;
  final ValueChanged<List<String>> onChanged;
  final int max;
  final String label;
  final String hint;

  @override
  State<SkillsPicker> createState() => _SkillsPickerState();
}

class _SkillsPickerState extends State<SkillsPicker> {
  final _query = TextEditingController();

  static const _curated = <String>[
    'Flutter', 'Dart', 'React', 'Next.js', 'Vue', 'Node.js', 'Python',
    'Django', 'Laravel', 'PHP', 'Java', 'Kotlin', 'Swift', 'Spring',
    'PostgreSQL', 'MySQL', 'MongoDB', 'Supabase', 'Firebase', 'REST',
    'GraphQL', 'Docker', 'Kubernetes', 'AWS', 'Google Cloud', 'CI/CD',
    'Figma', 'Adobe XD', 'Photoshop', 'Illustrator', 'After Effects',
    'Premiere', 'UI/UX', 'Design system', 'Prototyping', 'Motion design',
    'SEO', 'Google Ads', 'Meta Ads', 'Analytics', 'Copywriting',
    'Content strategy', 'Email marketing', 'Project management', 'Agile',
    'QA', 'Playwright', 'Cypress', 'Flutter test', 'Unity', 'Blender',
  ];

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _add(String skill) {
    final name = skill.trim();
    if (name.isEmpty) return;
    if (widget.value.length >= widget.max) return;
    if (widget.value.any((s) => s.toLowerCase() == name.toLowerCase())) return;
    widget.onChanged([...widget.value, name]);
    _query.clear();
    setState(() {});
  }

  void _remove(String skill) {
    widget.onChanged(widget.value.where((s) => s != skill).toList());
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130);
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478);
    final query = _query.text.trim();
    final matches = query.isEmpty
        ? const <String>[]
        : _curated
            .where((s) =>
                s.toLowerCase().contains(query.toLowerCase()) &&
                !widget.value.any((v) => v.toLowerCase() == s.toLowerCase()))
            .take(6)
            .toList();
    final exact = _curated.any((s) => s.toLowerCase() == query.toLowerCase());
    final atCap = widget.value.length >= widget.max;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              widget.label,
              style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: muted),
            ),
            const SizedBox(width: 6),
            Text(
              '${widget.value.length}/${widget.max}',
              style: TextStyle(fontSize: 10.5, color: muted),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (widget.value.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final skill in widget.value)
                  _SkillChip(
                    label: skill,
                    onRemove: () => _remove(skill),
                  ),
              ],
            ),
          ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF20263A) : const Color(0xFFF6F8FE),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: isDark
                    ? const Color(0xFF2A3147)
                    : const Color(0xFFE6EBF7)),
          ),
          child: Row(
            children: [
              Icon(Icons.search_rounded, size: 17, color: muted),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  controller: _query,
                  enabled: !atCap,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: _add,
                  style: TextStyle(fontSize: 13, color: ink),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 13),
                    hintText: atCap ? 'وصلت للحد الأقصى' : widget.hint,
                    hintStyle: TextStyle(fontSize: 12.5, color: muted),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (query.isNotEmpty && !atCap) ...[
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF171C2C) : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: isDark
                      ? const Color(0xFF2A3147)
                      : AppColors.lightTintBorder),
            ),
            child: Column(
              children: [
                for (final skill in matches)
                  InkWell(
                    onTap: () => _add(skill),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      child: Row(
                        children: [
                          const Icon(Icons.add_rounded,
                              size: 15, color: AppColors.brandViolet),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(skill,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12.5, color: ink)),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (matches.isEmpty && !exact)
                  InkWell(
                    onTap: () => _add(query),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      child: Row(
                        children: [
                          const Icon(Icons.add_rounded,
                              size: 15, color: AppColors.brandViolet),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              'ضيف "$query"',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, color: ink),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _SkillChip extends StatelessWidget {
  const _SkillChip({required this.label, required this.onRemove});

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.only(start: 10, end: 4),
      decoration: BoxDecoration(
        color: AppColors.brandViolet.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: AppColors.brandViolet,
            ),
          ),
          const SizedBox(width: 2),
          InkResponse(
            onTap: onRemove,
            radius: 14,
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.close_rounded,
                  size: 13, color: AppColors.brandViolet),
            ),
          ),
        ],
      ),
    );
  }
}
