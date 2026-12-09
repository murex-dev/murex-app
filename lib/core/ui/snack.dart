import 'package:flutter/material.dart';

/// The messenger every toast goes through, so one place can clear them.
final rootMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// A toast belongs to the screen that raised it. When the route changes it
/// goes with that screen instead of sitting over the next screen's buttons.
class SnackClearObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _clear();

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _clear();

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _clear();

  void _clear() => rootMessengerKey.currentState?.clearSnackBars();
}
