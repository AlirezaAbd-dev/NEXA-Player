import 'package:flutter/widgets.dart';
import 'package:nexa_player/core/di/injection.dart';
import 'app_session_persistence_service.dart';

/// Convenience lookup for the registered [AppSessionPersistenceService], or `null`
/// in isolated unit/widget tests where DI was not configured.
AppSessionPersistenceService? get activeSessionService =>
    getIt.isRegistered<AppSessionPersistenceService>()
        ? getIt<AppSessionPersistenceService>()
        : null;

/// Shared helpers for restoring and persisting library tab sort, filter, and scroll state.
abstract final class SessionTabStateHelper {
  static T resolveSort<T extends Enum>(
    String tabKey,
    List<T> values,
    T fallback,
  ) {
    final storedName = activeSessionService?.restoredLibraryUi.tabSortBy[tabKey];
    if (storedName == null) return fallback;
    for (final value in values) {
      if (value.name == storedName) return value;
    }
    return fallback;
  }

  static bool resolveAscending(String tabKey, {bool fallback = true}) {
    return activeSessionService?.restoredLibraryUi.tabSortAscending[tabKey] ??
        fallback;
  }

  static void saveSort<T extends Enum>(
    String tabKey,
    T sortBy,
    bool ascending,
  ) {
    activeSessionService?.saveTabSort(
      tabKey,
      sortBy: sortBy.name,
      ascending: ascending,
    );
  }

  static String resolveSongsSearchQuery() {
    return activeSessionService?.restoredLibraryUi.songsSearchQuery ?? '';
  }

  static void saveSongsSearchQuery(String query) {
    activeSessionService?.saveSongsSearchQuery(query);
  }

  static double? savedScrollOffset(String scrollKey) {
    return activeSessionService?.restoredLibraryUi.tabScrollOffsets[scrollKey];
  }

  static void saveScrollOffset(String scrollKey, double offset) {
    activeSessionService?.updateTabScrollOffset(scrollKey, offset);
  }
}

/// Mixin helper managing one-shot post-frame scroll restoration and throttled
/// scroll-offset saving without interfering with `ActiveTrackAutoScrollScope`.
mixin SessionScrollPersistenceMixin<T extends StatefulWidget> on State<T> {
  final Set<String> _restoredScrollKeys = {};

  /// Schedules a single jump to the persisted offset for [scrollKey] after
  /// the current frame finishes laying out scrollable content.
  void scheduleScrollRestoreOnce(
    ScrollController controller,
    String scrollKey,
  ) {
    if (_restoredScrollKeys.contains(scrollKey)) return;
    _restoredScrollKeys.add(scrollKey);

    final targetOffset = SessionTabStateHelper.savedScrollOffset(scrollKey);
    if (targetOffset == null || targetOffset <= 0) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !controller.hasClients) return;
      final maxExtent = controller.position.maxScrollExtent;
      final clamped = targetOffset.clamp(0.0, maxExtent);
      if (clamped > 0 && (controller.offset - clamped).abs() > 1.0) {
        controller.jumpTo(clamped);
      }
    });
  }

  /// Handles [ScrollNotification] updates from the hosted scrollable widget.
  bool handleScrollNotification(
    ScrollNotification notification,
    String scrollKey,
  ) {
    if (notification is ScrollUpdateNotification ||
        notification is ScrollEndNotification) {
      if (notification.metrics.axis == Axis.vertical) {
        SessionTabStateHelper.saveScrollOffset(
          scrollKey,
          notification.metrics.pixels,
        );
      }
    }
    return false;
  }
}
