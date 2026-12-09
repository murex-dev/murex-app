import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';

/// The approved app mark (geometric dog face, no wordmark). Falls back to a
/// plain square with the initials if the asset is ever missing.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 64, this.tint});

  final double size;

  /// Paints the mark in one colour, for the screens where the brand blue is
  /// already behind it and the blue mark would disappear into it.
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      AppConstants.logoAsset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      color: tint,
      colorBlendMode: tint == null ? null : BlendMode.srcIn,
      errorBuilder: (context, error, stackTrace) {
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Text(
            'MR',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: size * 0.38,
            ),
          ),
        );
      },
    );
  }
}
