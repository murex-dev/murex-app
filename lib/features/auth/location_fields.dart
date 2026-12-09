import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import 'places.dart';

/// Country and governorate.
///
/// The country is not a choice: the server detects it from the request and
/// stores it, so a profile cannot claim a country the person is not in. This
/// widget shows the detected country as a locked row and lets the person pick
/// only the governorate, from that country's own list. A country with no list
/// here still works: the governorate field takes a typed name instead.
class LocationFields extends StatelessWidget {
  const LocationFields({
    super.key,
    required this.country,
    required this.area,
    required this.onCountry,
    required this.onArea,
    this.countryLocked = false,
    this.detecting = false,
  });

  final String? country;
  final String? area;
  final ValueChanged<String?> onCountry;
  final ValueChanged<String?> onArea;

  /// True once the server told us the country: the row stops being a picker.
  final bool countryLocked;

  /// True while the detection call is in flight, so the row can say so
  /// instead of looking empty.
  final bool detecting;

  static List<String> countries() =>
      kPlaces.map((place) => place.name).toList();

  static List<String> areasOf(String? country) =>
      placeByName(country)?.governorates ?? const [];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final areas = areasOf(country);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              l10n.t('locationLabel'),
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF5B6478),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                l10n.t('locationLevelNote'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10, color: Color(0xFF9AA3B7)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Row(
          children: [
            Expanded(
              child: countryLocked
                  ? _LockedField(
                      value: country ?? '',
                      hint: l10n.t('countryDetecting'),
                      icon: Icons.public_rounded,
                    )
                  : _PickField(
                      value: detecting ? null : country,
                      hint: detecting
                          ? l10n.t('countryDetecting')
                          : l10n.t('countryLabel'),
                      icon: Icons.public_rounded,
                      onTap: detecting
                          ? null
                          : () async {
                              final picked = await _pick(
                                context,
                                title: l10n.t('countryLabel'),
                                options: countries(),
                                selected: country,
                                searchable: true,
                              );
                              if (picked != null) {
                                onCountry(picked);
                                onArea(null);
                              }
                            },
                    ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PickField(
                value: area,
                hint: l10n.t('governorateLabel'),
                icon: Icons.location_city_rounded,
                onTap: country == null
                    ? null
                    : () async {
                        // no list for this country: typed, never blocked
                        if (areas.isEmpty) {
                          final typed = await _askArea(context, area);
                          if (typed != null) onArea(typed);
                          return;
                        }
                        final picked = await _pick(
                          context,
                          title: l10n.t('governorateLabel'),
                          options: areas,
                          selected: area,
                          searchable: areas.length > 12,
                        );
                        if (picked != null) onArea(picked);
                      },
              ),
            ),
          ],
        ),
        if (countryLocked) ...[
          const SizedBox(height: 6),
          Text(
            l10n.t('countryLockedNote'),
            style: const TextStyle(fontSize: 10, color: Color(0xFF9AA3B7)),
          ),
        ],
      ],
    );
  }

  Future<String?> _askArea(BuildContext context, String? current) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController(text: current ?? '');
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.t('governorateLabel')),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          textInputAction: TextInputAction.done,
          onSubmitted: (text) => Navigator.of(dialogContext).pop(text.trim()),
          decoration: InputDecoration(hintText: l10n.t('governorateHint')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.t('cancel')),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: Text(l10n.t('confirm')),
          ),
        ],
      ),
    );
    if (value == null || value.isEmpty) return null;
    return value;
  }

  Future<String?> _pick(
    BuildContext context, {
    required String title,
    required List<String> options,
    String? selected,
    bool searchable = false,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => _PickSheet(
        title: title,
        options: options,
        selected: selected,
        searchable: searchable,
      ),
    );
  }
}

/// The list sheet. A searchable one filters as the person types, because 249
/// countries in one scroll is not a list, it is a chore.
class _PickSheet extends StatefulWidget {
  const _PickSheet({
    required this.title,
    required this.options,
    required this.selected,
    required this.searchable,
  });

  final String title;
  final List<String> options;
  final String? selected;
  final bool searchable;

  @override
  State<_PickSheet> createState() => _PickSheetState();
}

class _PickSheetState extends State<_PickSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final q = _query.trim();
    final visible = q.isEmpty
        ? widget.options
        : widget.options
            .where((option) => option.contains(q) ||
                option.toLowerCase().contains(q.toLowerCase()))
            .toList();
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
              child: Text(
                widget.title,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
            ),
            if (widget.searchable)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                child: TextField(
                  autofocus: false,
                  onChanged: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    hintText: l10n.t('searchListHint'),
                    isDense: true,
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    filled: true,
                    fillColor: const Color(0xFFF4F6FB),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            Flexible(
              child: visible.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
                      child: Text(
                        l10n.t('nothingFound'),
                        style: const TextStyle(color: Color(0xFF8A93A8)),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: visible.length,
                      itemBuilder: (context, index) {
                        final option = visible[index];
                        final isSelected = option == widget.selected;
                        return ListTile(
                          title: Text(option),
                          trailing: isSelected
                              ? const Icon(Icons.check_rounded,
                                  color: AppColors.lightAccent)
                              : null,
                          onTap: () => Navigator.of(context).pop(option),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The country row once the server has set it: it shows the value and a lock,
/// and it does not open anything.
class _LockedField extends StatelessWidget {
  const _LockedField({
    required this.value,
    required this.hint,
    required this.icon,
  });

  final String value;
  final String hint;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final filled = value.isNotEmpty;
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF2F8),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE3E7F2)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: const Color(0xFF6E7891)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              filled ? value : hint,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: filled ? FontWeight.w700 : FontWeight.w500,
                color: filled ? const Color(0xFF1B2130) : const Color(0xFF8A93A8),
              ),
            ),
          ),
          const Icon(Icons.lock_outline_rounded,
              size: 16, color: Color(0xFF8A93A8)),
        ],
      ),
    );
  }
}

class _PickField extends StatelessWidget {
  const _PickField({
    required this.value,
    required this.hint,
    required this.icon,
    required this.onTap,
  });

  final String? value;
  final String hint;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final filled = value != null && value!.isNotEmpty;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF4F6FB),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE8EBF3)),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: const Color(0xFF6E7891)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  filled ? value! : hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: filled ? FontWeight.w700 : FontWeight.w500,
                    color: filled
                        ? const Color(0xFF1B2130)
                        : const Color(0xFF8A93A8),
                  ),
                ),
              ),
              const Icon(Icons.expand_more_rounded,
                  size: 18, color: Color(0xFF8A93A8)),
            ],
          ),
        ),
      ),
    );
  }
}
