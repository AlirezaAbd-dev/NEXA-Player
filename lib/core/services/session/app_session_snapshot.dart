import 'dart:convert';
import 'package:equatable/equatable.dart';
import '../../../app/routes.dart';
import '../../../features/player/domain/entities/queue_context.dart';
import '../../../shared/models/track.dart';

/// Root versioned snapshot capturing full app session state across restarts:
/// playback queue & position, navigation route & folder stack, and tab UI state.
class AppSessionSnapshot extends Equatable {
  const AppSessionSnapshot({
    this.version = currentVersion,
    this.playback = const PlaybackSessionSnapshot(),
    this.navigation = const NavigationSessionSnapshot(),
    this.libraryUi = const LibraryUiStateSnapshot(),
    this.updatedAtMs = 0,
  });

  static const int currentVersion = 1;

  final int version;
  final PlaybackSessionSnapshot playback;
  final NavigationSessionSnapshot navigation;
  final LibraryUiStateSnapshot libraryUi;
  final int updatedAtMs;

  AppSessionSnapshot copyWith({
    int? version,
    PlaybackSessionSnapshot? playback,
    NavigationSessionSnapshot? navigation,
    LibraryUiStateSnapshot? libraryUi,
    int? updatedAtMs,
  }) {
    return AppSessionSnapshot(
      version: version ?? this.version,
      playback: playback ?? this.playback,
      navigation: navigation ?? this.navigation,
      libraryUi: libraryUi ?? this.libraryUi,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'version': version,
      'updatedAtMs': updatedAtMs,
      'playback': playback.toJson(),
      'navigation': navigation.toJson(),
      'libraryUi': libraryUi.toJson(),
    };
  }

  String toJsonString() => jsonEncode(toJson());

  factory AppSessionSnapshot.fromJson(Map<String, dynamic> json) {
    final playbackRaw = json['playback'];
    final navigationRaw = json['navigation'];
    final libraryUiRaw = json['libraryUi'];

    return AppSessionSnapshot(
      version: (json['version'] as num?)?.toInt() ?? currentVersion,
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
      playback: playbackRaw is Map<String, dynamic>
          ? PlaybackSessionSnapshot.fromJson(playbackRaw)
          : const PlaybackSessionSnapshot(),
      navigation: navigationRaw is Map<String, dynamic>
          ? NavigationSessionSnapshot.fromJson(navigationRaw)
          : const NavigationSessionSnapshot(),
      libraryUi: libraryUiRaw is Map<String, dynamic>
          ? LibraryUiStateSnapshot.fromJson(libraryUiRaw)
          : const LibraryUiStateSnapshot(),
    );
  }

  static AppSessionSnapshot? tryParseJsonString(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AppSessionSnapshot.fromJson(decoded);
      }
    } catch (_) {
      // Ignore malformed persisted snapshots and degrade safely.
    }
    return null;
  }

  @override
  List<Object?> get props => [
        version,
        playback,
        navigation,
        libraryUi,
        updatedAtMs,
      ];
}

/// Persisted snapshot of the active audio queue, active track, and position.
class PlaybackSessionSnapshot extends Equatable {
  const PlaybackSessionSnapshot({
    this.queueTrackIds = const [],
    this.originalTrackIds = const [],
    this.playNextTrackIds = const [],
    this.currentIndex = -1,
    this.currentTrackId,
    this.fallbackCurrentTrackMap,
    this.positionMs = 0,
    this.speed = 1.0,
    this.volume = 1.0,
    this.wasPlaying = false,
    this.queueContextType,
    this.queueContextId,
    this.queueContextTitle,
  });

  final List<String> queueTrackIds;
  final List<String> originalTrackIds;
  final List<String> playNextTrackIds;
  final int currentIndex;
  final String? currentTrackId;
  final Map<String, dynamic>? fallbackCurrentTrackMap;
  final int positionMs;
  final double speed;
  final double volume;
  final bool wasPlaying;
  final QueueCollectionType? queueContextType;
  final String? queueContextId;
  final String? queueContextTitle;

  bool get hasSession =>
      queueTrackIds.isNotEmpty ||
      (currentTrackId != null && currentTrackId!.isNotEmpty) ||
      fallbackCurrentTrackMap != null;

  QueueContext? toQueueContext() {
    final type = queueContextType;
    final id = queueContextId;
    if (type == null || id == null || id.isEmpty) return null;
    return QueueContext(
      collectionType: type,
      collectionId: id,
      collectionTitle: queueContextTitle,
    );
  }

  Track? tryParseFallbackTrack() {
    final map = fallbackCurrentTrackMap;
    if (map == null) return null;
    try {
      return Track.fromMap(map);
    } catch (_) {
      return null;
    }
  }

  PlaybackSessionSnapshot copyWith({
    List<String>? queueTrackIds,
    List<String>? originalTrackIds,
    List<String>? playNextTrackIds,
    int? currentIndex,
    String? currentTrackId,
    bool clearCurrentTrack = false,
    Map<String, dynamic>? fallbackCurrentTrackMap,
    int? positionMs,
    double? speed,
    double? volume,
    bool? wasPlaying,
    QueueCollectionType? queueContextType,
    String? queueContextId,
    String? queueContextTitle,
    bool clearQueueContext = false,
  }) {
    return PlaybackSessionSnapshot(
      queueTrackIds: queueTrackIds ?? this.queueTrackIds,
      originalTrackIds: originalTrackIds ?? this.originalTrackIds,
      playNextTrackIds: playNextTrackIds ?? this.playNextTrackIds,
      currentIndex: currentIndex ?? this.currentIndex,
      currentTrackId:
          clearCurrentTrack ? null : (currentTrackId ?? this.currentTrackId),
      fallbackCurrentTrackMap: clearCurrentTrack
          ? null
          : (fallbackCurrentTrackMap ?? this.fallbackCurrentTrackMap),
      positionMs: positionMs ?? this.positionMs,
      speed: speed ?? this.speed,
      volume: volume ?? this.volume,
      wasPlaying: wasPlaying ?? this.wasPlaying,
      queueContextType: clearQueueContext
          ? null
          : (queueContextType ?? this.queueContextType),
      queueContextId:
          clearQueueContext ? null : (queueContextId ?? this.queueContextId),
      queueContextTitle: clearQueueContext
          ? null
          : (queueContextTitle ?? this.queueContextTitle),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'queueTrackIds': queueTrackIds,
      'originalTrackIds': originalTrackIds,
      'playNextTrackIds': playNextTrackIds,
      'currentIndex': currentIndex,
      'currentTrackId': currentTrackId,
      'fallbackCurrentTrackMap': fallbackCurrentTrackMap,
      'positionMs': positionMs,
      'speed': speed,
      'volume': volume,
      'wasPlaying': wasPlaying,
      'queueContextType': queueContextType?.name,
      'queueContextId': queueContextId,
      'queueContextTitle': queueContextTitle,
    };
  }

  factory PlaybackSessionSnapshot.fromJson(Map<String, dynamic> json) {
    QueueCollectionType? contextType;
    final rawType = json['queueContextType'] as String?;
    if (rawType != null) {
      for (final value in QueueCollectionType.values) {
        if (value.name == rawType) {
          contextType = value;
          break;
        }
      }
    }

    final rawFallback = json['fallbackCurrentTrackMap'];
    return PlaybackSessionSnapshot(
      queueTrackIds: _parseStringList(json['queueTrackIds']),
      originalTrackIds: _parseStringList(json['originalTrackIds']),
      playNextTrackIds: _parseStringList(json['playNextTrackIds']),
      currentIndex: (json['currentIndex'] as num?)?.toInt() ?? -1,
      currentTrackId: json['currentTrackId'] as String?,
      fallbackCurrentTrackMap: rawFallback is Map<String, dynamic>
          ? Map<String, dynamic>.from(rawFallback)
          : null,
      positionMs: ((json['positionMs'] as num?)?.toInt() ?? 0).clamp(0, 1 << 30),
      speed: ((json['speed'] as num?)?.toDouble() ?? 1.0).clamp(0.25, 3.0),
      volume: ((json['volume'] as num?)?.toDouble() ?? 1.0).clamp(0.0, 1.0),
      wasPlaying: json['wasPlaying'] == true,
      queueContextType: contextType,
      queueContextId: json['queueContextId'] as String?,
      queueContextTitle: json['queueContextTitle'] as String?,
    );
  }

  @override
  List<Object?> get props => [
        queueTrackIds,
        originalTrackIds,
        playNextTrackIds,
        currentIndex,
        currentTrackId,
        fallbackCurrentTrackMap,
        positionMs,
        speed,
        volume,
        wasPlaying,
        queueContextType,
        queueContextId,
        queueContextTitle,
      ];
}

/// Persisted snapshot of the active navigation tab, pushed overlay, and folder stack.
class NavigationSessionSnapshot extends Equatable {
  const NavigationSessionSnapshot({
    this.activeShellRoute = AppRoutes.songs,
    this.pushedRoute,
    this.pushedEntityId,
    this.folderNavigationStack = const [],
  });

  final String activeShellRoute;
  final String? pushedRoute;
  final String? pushedEntityId;
  final List<String> folderNavigationStack;

  NavigationSessionSnapshot copyWith({
    String? activeShellRoute,
    String? pushedRoute,
    bool clearPushedRoute = false,
    String? pushedEntityId,
    bool clearPushedEntityId = false,
    List<String>? folderNavigationStack,
  }) {
    return NavigationSessionSnapshot(
      activeShellRoute: activeShellRoute ?? this.activeShellRoute,
      pushedRoute: clearPushedRoute ? null : (pushedRoute ?? this.pushedRoute),
      pushedEntityId:
          clearPushedEntityId ? null : (pushedEntityId ?? this.pushedEntityId),
      folderNavigationStack:
          folderNavigationStack ?? this.folderNavigationStack,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'activeShellRoute': activeShellRoute,
      'pushedRoute': pushedRoute,
      'pushedEntityId': pushedEntityId,
      'folderNavigationStack': folderNavigationStack,
    };
  }

  factory NavigationSessionSnapshot.fromJson(Map<String, dynamic> json) {
    return NavigationSessionSnapshot(
      activeShellRoute:
          (json['activeShellRoute'] as String?) ?? AppRoutes.songs,
      pushedRoute: json['pushedRoute'] as String?,
      pushedEntityId: json['pushedEntityId'] as String?,
      folderNavigationStack: _parseStringList(json['folderNavigationStack']),
    );
  }

  @override
  List<Object?> get props => [
        activeShellRoute,
        pushedRoute,
        pushedEntityId,
        folderNavigationStack,
      ];
}

/// Persisted library UI controls (sort preferences, filters, and scroll positions).
class LibraryUiStateSnapshot extends Equatable {
  const LibraryUiStateSnapshot({
    this.tabSortBy = const {},
    this.tabSortAscending = const {},
    this.songsSearchQuery = '',
    this.tabScrollOffsets = const {},
  });

  final Map<String, String> tabSortBy;
  final Map<String, bool> tabSortAscending;
  final String songsSearchQuery;
  final Map<String, double> tabScrollOffsets;

  LibraryUiStateSnapshot copyWith({
    Map<String, String>? tabSortBy,
    Map<String, bool>? tabSortAscending,
    String? songsSearchQuery,
    Map<String, double>? tabScrollOffsets,
  }) {
    return LibraryUiStateSnapshot(
      tabSortBy: tabSortBy ?? this.tabSortBy,
      tabSortAscending: tabSortAscending ?? this.tabSortAscending,
      songsSearchQuery: songsSearchQuery ?? this.songsSearchQuery,
      tabScrollOffsets: tabScrollOffsets ?? this.tabScrollOffsets,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'tabSortBy': tabSortBy,
      'tabSortAscending': tabSortAscending,
      'songsSearchQuery': songsSearchQuery,
      'tabScrollOffsets': tabScrollOffsets,
    };
  }

  factory LibraryUiStateSnapshot.fromJson(Map<String, dynamic> json) {
    return LibraryUiStateSnapshot(
      tabSortBy: _parseStringMap(json['tabSortBy']),
      tabSortAscending: _parseBoolMap(json['tabSortAscending']),
      songsSearchQuery: (json['songsSearchQuery'] as String?) ?? '',
      tabScrollOffsets: _parseDoubleMap(json['tabScrollOffsets']),
    );
  }

  @override
  List<Object?> get props => [
        tabSortBy,
        tabSortAscending,
        songsSearchQuery,
        tabScrollOffsets,
      ];
}

List<String> _parseStringList(dynamic value) {
  if (value is! List) return const [];
  return value.whereType<String>().toList(growable: false);
}

Map<String, String> _parseStringMap(dynamic value) {
  if (value is! Map) return const {};
  final result = <String, String>{};
  for (final entry in value.entries) {
    if (entry.key is String && entry.value is String) {
      result[entry.key as String] = entry.value as String;
    }
  }
  return result;
}

Map<String, bool> _parseBoolMap(dynamic value) {
  if (value is! Map) return const {};
  final result = <String, bool>{};
  for (final entry in value.entries) {
    if (entry.key is String && entry.value is bool) {
      result[entry.key as String] = entry.value as bool;
    }
  }
  return result;
}

Map<String, double> _parseDoubleMap(dynamic value) {
  if (value is! Map) return const {};
  final result = <String, double>{};
  for (final entry in value.entries) {
    if (entry.key is String && entry.value is num) {
      final offset = (entry.value as num).toDouble();
      if (offset.isFinite && offset >= 0) {
        result[entry.key as String] = offset;
      }
    }
  }
  return result;
}
