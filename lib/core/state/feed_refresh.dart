import 'package:flutter/foundation.dart';

/// Bumped after a post is published so the home feed reloads instead of
/// showing the list it fetched before the post existed.
final ValueNotifier<int> feedRefresh = ValueNotifier<int>(0);

/// Ask the home feed to fetch again.
void bumpFeedRefresh() => feedRefresh.value++;
