import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/services/session/session_tab_state_helper.dart';
import '../shared/models/album.dart';
import '../shared/models/artist.dart';
import '../shared/models/playlist.dart';

/// Pushes a full-screen detail route using [GoRouter] when available in the
/// widget tree, falling back to the root [Navigator] in isolated widget tests.
Future<T?> pushDetailScreen<T>(
  BuildContext context, {
  required String route,
  required Object extra,
  required WidgetBuilder fallbackBuilder,
}) async {
  final entityId = switch (extra) {
    Album a => a.id,
    Artist a => a.id,
    Playlist p => p.id,
    _ => null,
  };
  final sessionService = activeSessionService;
  sessionService?.savePushedRoute(route, entityId: entityId);

  try {
    if (GoRouter.maybeOf(context) != null) {
      return await context.push<T>(route, extra: extra);
    }
    return await Navigator.of(context, rootNavigator: true).push<T>(
      MaterialPageRoute<T>(builder: fallbackBuilder),
    );
  } finally {
    // Only clear pushedRoute when the originating screen is still mounted (user popped back),
    // never when the widget tree is unmounting/disposing during app shutdown.
    if (context.mounted &&
        sessionService?.snapshot.navigation.pushedRoute == route &&
        sessionService?.snapshot.navigation.pushedEntityId == entityId) {
      sessionService?.clearPushedRoute();
    }
  }
}
