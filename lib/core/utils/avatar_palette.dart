import 'package:flutter/material.dart';

/// A stable colour per account, derived from its id, so the same person keeps
/// the same colour on every screen instead of every avatar looking alike.
const List<Color> _palette = [
  Color(0xFF2563EB),
  Color(0xFF7C3AED),
  Color(0xFF0E9F9A),
  Color(0xFFE0562B),
  Color(0xFFDB2777),
  Color(0xFF16A34A),
  Color(0xFFB45309),
  Color(0xFF4F46E5),
];

Color avatarColorFor(String? id) {
  final value = (id ?? '').trim();
  if (value.isEmpty) return _palette.first;
  var hash = 7;
  for (final unit in value.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return _palette[hash % _palette.length];
}

String avatarInitialFor(String? name) {
  final value = (name ?? '').trim();
  if (value.isEmpty) return '؟';
  return value.characters.first;
}
