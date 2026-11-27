import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../../models/media_item.dart';
import '../../../models/project_session.dart';
import '../../../providers/sessions_provider.dart';
import 'media_stage.dart';
import 'results_library_view.dart';

/// Studio Results tab: plays video and audio artifacts and switches between variations.
class ResultsTab extends ConsumerStatefulWidget {
  const ResultsTab({super.key, required this.session});

  final ProjectSession session;

  @override
  ConsumerState<ResultsTab> createState() => _ResultsTabState();
}

class _ResultsTabState extends ConsumerState<ResultsTab>
    with SingleTickerProviderStateMixin {
  late final Player _player;
  late final VideoController _videoController;
  late final AnimationController _waveAnimController;

  final List<StreamSubscription<dynamic>> _subs = [];

  ResultsViewMode _viewMode = ResultsViewMode.player;
  MediaFilter _filter = MediaFilter.all;
  String? _selectedDeliveryGroup;
  String? _loadedPath;
  DateTime? _loadedModifiedAt;
  String? _loadedTimestampsPath;
  AudioMetadata? _audioMetadata;

  bool _isPlaying = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double _volume = 100.0;
  double _lastNonZeroVolume = 100.0;

  @override
  void initState() {
    super.initState();
    _player = Player();
    _videoController = VideoController(_player);
    _waveAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );

    _subs.addAll([
      _player.stream.playing.listen((playing) {
        if (!mounted) return;
        setState(() => _isPlaying = playing);
        if (playing) {
          _waveAnimController.repeat(reverse: true);
        } else {
          _waveAnimController.stop();
        }
      }),
      _player.stream.position.listen((position) {
        if (!mounted) return;
        setState(() => _position = position);
      }),
      _player.stream.duration.listen((duration) {
        if (!mounted) return;
        setState(() => _duration = duration);
      }),
      _player.stream.volume.listen((volume) {
        if (!mounted) return;
        setState(() {
          _volume = volume;
          if (volume > 0) _lastNonZeroVolume = volume;
        });
      }),
      _player.stream.completed.listen((completed) {
        if (!mounted || !completed) return;
        setState(() {
          _isPlaying = false;
          _waveAnimController.stop();
        });
      }),
    ]);

    unawaited(_syncMedia(widget.session.selectedMedia));
  }

  @override
  void didUpdateWidget(covariant ResultsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldMedia = oldWidget.session.selectedMedia;
    final newMedia = widget.session.selectedMedia;

    if (oldMedia?.path != newMedia?.path ||
        oldMedia?.modifiedAt != newMedia?.modifiedAt ||
        oldMedia?.timestampsJsonPath != newMedia?.timestampsJsonPath) {
      unawaited(_syncMedia(newMedia));
    }
  }

  @override
  void dispose() {
    for (final sub in _subs) {
      sub.cancel();
    }
    _waveAnimController.dispose();
    unawaited(_player.dispose());
    super.dispose();
  }

  Future<void> _syncMedia(MediaItem? item) async {
    if (item == null) {
      if (_loadedPath != null) {
        _loadedPath = null;
        _loadedModifiedAt = null;
        _loadedTimestampsPath = null;
        _audioMetadata = null;
        await _player.stop();
        if (mounted) {
          setState(() {
            _position = Duration.zero;
            _duration = Duration.zero;
          });
        }
      }
      return;
    }

    if (item.timestampsJsonPath != _loadedTimestampsPath) {
      _loadedTimestampsPath = item.timestampsJsonPath;
      unawaited(_loadAudioMetadata(item.timestampsJsonPath));
    }

    final shouldReloadMedia =
        item.path != _loadedPath || item.modifiedAt != _loadedModifiedAt;
    if (!shouldReloadMedia) return;

    _loadedPath = item.path;
    _loadedModifiedAt = item.modifiedAt;
    if (mounted) {
      setState(() {
        _position = Duration.zero;
        _duration = Duration.zero;
      });
    }

    await _player.open(Media(item.path), play: false);
  }

  Future<void> _loadAudioMetadata(String? jsonPath) async {
    if (jsonPath == null) {
      if (mounted) setState(() => _audioMetadata = null);
      return;
    }

    try {
      final raw = await File(jsonPath).readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      final meta = AudioMetadata(
        voice: decoded['voice'] as String?,
        rate: decoded['rate'] as String?,
        durationSeconds: (decoded['duration'] as num?)?.toDouble(),
        masteredLufs: (decoded['mastered_lufs'] as num?)?.toDouble(),
        wordCount: (decoded['word_count'] as num?)?.toInt(),
      );
      if (mounted && _loadedTimestampsPath == jsonPath) {
        setState(() => _audioMetadata = meta);
      }
    } catch (_) {
      if (mounted && _loadedTimestampsPath == jsonPath) {
        setState(() => _audioMetadata = null);
      }
    }
  }

  Future<void> _toggleMute() async {
    if (_volume > 0) {
      _lastNonZeroVolume = _volume;
      await _player.setVolume(0);
    } else {
      await _player.setVolume(_lastNonZeroVolume > 0 ? _lastNonZeroVolume : 100);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.session.mediaItems;
    final selected = widget.session.selectedMedia;

    if (items.isEmpty || selected == null) {
      return EmptyResultsView(
        onGoToCanvas: () => ref
            .read(sessionsProvider.notifier)
            .setStudioTab(widget.session.id, StudioTab.canvas),
        onReload: () =>
            ref.read(sessionsProvider.notifier).refreshProject(widget.session.id),
      );
    }

    final deliveryGroups = widget.session.deliveryGroups;
    final favoriteIds = widget.session.favoriteMediaIds;
    final activeDeliveryGroup =
        (_selectedDeliveryGroup != null &&
            deliveryGroups.contains(_selectedDeliveryGroup))
        ? _selectedDeliveryGroup
        : null;

    final deliveryScopedItems = activeDeliveryGroup == null
        ? items
        : items
            .where((item) => item.deliveryGroup == activeDeliveryGroup)
            .toList();

    final videoCount = deliveryScopedItems
        .where((e) => e.kind == MediaKind.video)
        .length;
    final audioCount = deliveryScopedItems
        .where((e) => e.kind == MediaKind.audio)
        .length;
    final favoriteCount = deliveryScopedItems
        .where((e) => favoriteIds.contains(e.id))
        .length;

    final filteredItems = deliveryScopedItems.where((item) {
      return switch (_filter) {
        MediaFilter.all => true,
        MediaFilter.video => item.kind == MediaKind.video,
        MediaFilter.audio => item.kind == MediaKind.audio,
        MediaFilter.favorites => favoriteIds.contains(item.id),
      };
    }).toList();

    final showDeliveryTags = deliveryGroups.length > 1;
    final notifier = ref.read(sessionsProvider.notifier);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ResultsToolbar(
            totalCount: items.length,
            viewMode: _viewMode,
            onViewModeChanged: (next) => setState(() => _viewMode = next),
            filter: _filter,
            onFilterChanged: (next) => setState(() => _filter = next),
            scopedTotal: deliveryScopedItems.length,
            videosCount: videoCount,
            audiosCount: audioCount,
            favoritesCount: favoriteCount,
            deliveryGroups: deliveryGroups,
            activeDeliveryGroup: activeDeliveryGroup,
            onDeliveryGroupChanged: (group) =>
                setState(() => _selectedDeliveryGroup = group),
            showHeader: true,
            showFilters: _viewMode == ResultsViewMode.library,
          ),
          const SizedBox(height: 12),
          if (_viewMode == ResultsViewMode.player) ...[
            Expanded(
              flex: 3,
              child: MediaStage(
                item: selected,
                player: _player,
                videoController: _videoController,
                waveAnimation: _waveAnimController,
                audioMetadata: _audioMetadata,
                isPlaying: _isPlaying,
                position: _position,
                duration: _duration,
                volume: _volume,
                showDeliveryBadge: showDeliveryTags,
                isFavorite: favoriteIds.contains(selected.id),
                onToggleMute: _toggleMute,
                onToggleFavorite: () => notifier.toggleFavoriteMedia(
                  widget.session.id,
                  selected.id,
                ),
              ),
            ),
            const SizedBox(height: 12),
            ResultsToolbar(
              totalCount: items.length,
              viewMode: _viewMode,
              onViewModeChanged: (next) => setState(() => _viewMode = next),
              filter: _filter,
              onFilterChanged: (next) => setState(() => _filter = next),
              scopedTotal: deliveryScopedItems.length,
              videosCount: videoCount,
              audiosCount: audioCount,
              favoritesCount: favoriteCount,
              deliveryGroups: deliveryGroups,
              activeDeliveryGroup: activeDeliveryGroup,
              onDeliveryGroupChanged: (group) =>
                  setState(() => _selectedDeliveryGroup = group),
              showHeader: false,
              showFilters: true,
            ),
            const SizedBox(height: 10),
            ResultsStrip(
              items: filteredItems,
              selectedId: selected.id,
              favoriteIds: favoriteIds,
              showDeliveryTags: showDeliveryTags,
              filter: _filter,
              onSelect: (item) =>
                  notifier.selectMedia(widget.session.id, item.id),
              onToggleFavorite: (item) =>
                  notifier.toggleFavoriteMedia(widget.session.id, item.id),
            ),
          ] else
            Expanded(
              child: ResultsLibraryGrid(
                items: filteredItems,
                selectedId: selected.id,
                favoriteIds: favoriteIds,
                showDeliveryTags: showDeliveryTags,
                filter: _filter,
                onSelect: (item) {
                  notifier.selectMedia(widget.session.id, item.id);
                  setState(() => _viewMode = ResultsViewMode.player);
                },
                onToggleFavorite: (item) =>
                    notifier.toggleFavoriteMedia(widget.session.id, item.id),
              ),
            ),
        ],
      ),
    );
  }
}
