import 'dart:collection';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:nexa_player/core/di/injection.dart';
import 'package:nexa_player/core/services/artwork/artwork_resolution_service.dart';
import 'package:nexa_player/shared/models/album.dart';
import 'package:nexa_player/shared/models/track.dart';

/// Displays artwork from either network URLs or local cached files, with
/// optional lazy off-thread extraction fallback via [IArtworkResolutionService]
/// when [artworkUri] is null, empty, or unreadable.
///
/// Uses a bounded in-memory URI cache and a queued concurrency limiter so
/// visible tiles never silently drop artwork resolution during fast scrolling.
class NexaArtworkImage extends StatefulWidget {
  const NexaArtworkImage({
    super.key,
    required this.fallbackBuilder,
    this.artworkUri,
    this.track,
    this.album,
    this.albumTracks = const [],
    this.artworkService,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.cacheWidth = 200,
    this.borderRadius,
  });

  final String? artworkUri;
  final Track? track;
  final Album? album;
  final List<Track> albumTracks;
  final IArtworkResolutionService? artworkService;
  final double? width;
  final double? height;
  final BoxFit fit;
  final int cacheWidth;
  final BorderRadius? borderRadius;
  final WidgetBuilder fallbackBuilder;

  @override
  State<NexaArtworkImage> createState() => _NexaArtworkImageState();
}

class _NexaArtworkImageState extends State<NexaArtworkImage> {
  String? _resolvedUri;
  bool _resolutionAttempted = false;

  static const int _maxCacheEntries = 500;
  static const int _maxConcurrentResolutions = 4;
  static final Set<String> _missingFilesCache = <String>{};
  static final Map<String, String> _resolvedUriCache = <String, String>{};
  static final Queue<VoidCallback> _pendingResolutions = Queue<VoidCallback>();
  static int _activeResolutions = 0;

  @override
  void initState() {
    super.initState();
    _syncInitialUri();
    _maybeResolveLazily();
  }

  @override
  void didUpdateWidget(NexaArtworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextUri =
        widget.artworkUri ?? widget.track?.artworkUri ?? widget.album?.artworkUri;
    final oldUri = oldWidget.artworkUri ??
        oldWidget.track?.artworkUri ??
        oldWidget.album?.artworkUri;
    if (oldUri != nextUri ||
        oldWidget.track?.id != widget.track?.id ||
        oldWidget.album?.id != widget.album?.id) {
      _resolutionAttempted = false;
      _syncInitialUri();
      _maybeResolveLazily();
    }
  }

  String? get _cacheKey {
    if (widget.track != null) return 'track:${widget.track!.id}';
    if (widget.album != null) return 'album:${widget.album!.id}';
    return null;
  }

  void _syncInitialUri() {
    final direct =
        widget.artworkUri ?? widget.track?.artworkUri ?? widget.album?.artworkUri;
    if (direct != null && direct.isNotEmpty) {
      final clean = _stripFileScheme(direct);
      if (!_missingFilesCache.contains(clean)) {
        _resolvedUri = direct;
        return;
      }
    }
    final key = _cacheKey;
    if (key != null && _resolvedUriCache.containsKey(key)) {
      final cached = _resolvedUriCache[key]!;
      if (!_missingFilesCache.contains(_stripFileScheme(cached))) {
        _resolvedUri = cached;
        return;
      }
    }
    _resolvedUri = direct;
  }

  IArtworkResolutionService? get _effectiveService {
    if (widget.artworkService != null) return widget.artworkService;
    if (getIt.isRegistered<IArtworkResolutionService>()) {
      return getIt<IArtworkResolutionService>();
    }
    return null;
  }

  static void _rememberMissingFile(String path) {
    if (_missingFilesCache.length >= _maxCacheEntries) {
      _missingFilesCache.clear();
    }
    _missingFilesCache.add(path);
  }

  static void _rememberResolvedUri(String key, String uri) {
    if (_resolvedUriCache.length >= _maxCacheEntries) {
      _resolvedUriCache.remove(_resolvedUriCache.keys.first);
    }
    _resolvedUriCache[key] = uri;
  }

  static void _drainQueue() {
    while (_activeResolutions < _maxConcurrentResolutions &&
        _pendingResolutions.isNotEmpty) {
      final next = _pendingResolutions.removeFirst();
      next();
    }
  }

  void _maybeResolveLazily() {
    if (_resolutionAttempted) return;
    final current = _resolvedUri;
    if (current != null && current.isNotEmpty) {
      if (current.startsWith('http://') || current.startsWith('https://')) {
        return;
      }
      final clean = _stripFileScheme(current);
      if (!_missingFilesCache.contains(clean)) {
        // Verify asynchronously off the UI isolate rather than blocking with existsSync.
        File(clean).exists().then((exists) {
          if (exists) {
            final key = _cacheKey;
            if (key != null) _rememberResolvedUri(key, current);
            return;
          }
          _rememberMissingFile(clean);
          if (mounted) {
            _enqueueResolveFromService();
          }
        });
        return;
      }
    }

    _enqueueResolveFromService();
  }

  void _enqueueResolveFromService() {
    if (_resolutionAttempted) return;
    final service = _effectiveService;
    if (service == null) return;
    if (widget.track == null && widget.album == null) return;

    if (_activeResolutions < _maxConcurrentResolutions) {
      _startResolution(service);
    } else {
      _pendingResolutions.add(() {
        if (!mounted || _resolutionAttempted) return;
        final svc = _effectiveService;
        if (svc == null) return;
        _startResolution(svc);
      });
    }
  }

  void _startResolution(IArtworkResolutionService service) {
    if (_resolutionAttempted) return;
    _resolutionAttempted = true;
    _activeResolutions++;

    Future<String?>? future;
    if (widget.track != null) {
      future = service.resolveTrackArtwork(widget.track!);
    } else if (widget.album != null) {
      future = service.resolveAlbumArtwork(
        widget.album!,
        tracks: widget.albumTracks,
      );
    }

    if (future == null) {
      _activeResolutions =
          (_activeResolutions - 1).clamp(0, _maxConcurrentResolutions);
      _drainQueue();
      return;
    }

    future.then((resolved) {
      if (resolved != null && resolved.isNotEmpty) {
        _missingFilesCache.remove(_stripFileScheme(resolved));
        final key = _cacheKey;
        if (key != null) {
          _rememberResolvedUri(key, resolved);
        }
        if (mounted && resolved != _resolvedUri) {
          setState(() {
            _resolvedUri = resolved;
          });
        }
      }
    }).whenComplete(() {
      _activeResolutions =
          (_activeResolutions - 1).clamp(0, _maxConcurrentResolutions);
      _drainQueue();
    });
  }

  static String _stripFileScheme(String uri) =>
      uri.startsWith('file://') ? uri.substring(7) : uri;

  @override
  Widget build(BuildContext context) {
    final uri = _resolvedUri;
    Widget content;

    if (uri != null && uri.isNotEmpty) {
      if (uri.startsWith('http://') || uri.startsWith('https://')) {
        content = Image.network(
          uri,
          width: widget.width,
          height: widget.height,
          fit: widget.fit,
          cacheWidth: widget.cacheWidth,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => widget.fallbackBuilder(context),
        );
      } else {
        final clean = _stripFileScheme(uri);
        if (_missingFilesCache.contains(clean)) {
          content = widget.fallbackBuilder(context);
        } else {
          content = Image.file(
            File(clean),
            width: widget.width,
            height: widget.height,
            fit: widget.fit,
            cacheWidth: widget.cacheWidth,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) {
              _rememberMissingFile(clean);
              return widget.fallbackBuilder(context);
            },
          );
        }
      }
    } else {
      content = widget.fallbackBuilder(context);
    }

    if (widget.borderRadius != null) {
      return ClipRRect(
        borderRadius: widget.borderRadius!,
        child: content,
      );
    }
    return content;
  }
}
