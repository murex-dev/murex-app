import 'package:flutter/material.dart';

import 'shimmer.dart';

/// Loading placeholder mimicking post rows (spec §7: a skeleton instead of a
/// blank screen). The blocks shimmer so the screen looks alive while it waits.
class LoadingSkeleton extends StatelessWidget {
  const LoadingSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    // A plain shrink-wrapped list, not a viewport: this widget is dropped in
    // two places inside another scrolling list (explore and the profile tabs),
    // and a nested viewport there threw "vertical viewport was given unbounded
    // height" and painted the red error box instead of the skeleton.
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
      itemCount: 3,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        return Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF171717)
                : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF232A44)
                  : const Color(0xFFE9EDFB),
            ),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ShimmerBox(width: 46, height: 46, circle: true),
                  SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ShimmerBox(width: 110, height: 11),
                      SizedBox(height: 7),
                      ShimmerBox(width: 74, height: 9),
                    ],
                  ),
                ],
              ),
              SizedBox(height: 14),
              ShimmerBox(height: 11),
              SizedBox(height: 7),
              ShimmerBox(width: 220, height: 11),
              SizedBox(height: 14),
              ShimmerBox(height: 120, radius: 14),
            ],
          ),
        );
      },
    );
  }
}
