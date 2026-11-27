import 'package:flutter/material.dart';

import '../../../models/media_item.dart';
import '../../../theme/motion_forge_theme.dart';

/// Filter options for displayed media items in the Results tab.
enum MediaFilter { all, video, audio, favorites }

/// View modes for the Results tab.
enum ResultsViewMode { player, library }

/// Formats a byte count into a compact human-readable string (B, KB, MB).
String formatMediaBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(0)} KB';
  final mb = kb / 1024;
  return '${mb.toStringAsFixed(1)} MB';
}

/// Header and filter toolbar for the Studio Results tab.
class ResultsToolbar extends StatelessWidget {
  const ResultsToolbar({
    super.key,
    required this.totalCount,
    required this.viewMode,
    required this.onViewModeChanged,
    required this.filter,
    required this.onFilterChanged,
    required this.scopedTotal,
    required this.videosCount,
    required this.audiosCount,
    required this.favoritesCount,
    required this.deliveryGroups,
    required this.activeDeliveryGroup,
    required this.onDeliveryGroupChanged,
    this.showHeader = true,
    this.showFilters = true,
  });

  final int totalCount;
  final ResultsViewMode viewMode;
  final ValueChanged<ResultsViewMode> onViewModeChanged;
  final MediaFilter filter;
  final ValueChanged<MediaFilter> onFilterChanged;
  final int scopedTotal;
  final int videosCount;
  final int audiosCount;
  final int favoritesCount;
  final List<String> deliveryGroups;
  final String? activeDeliveryGroup;
  final ValueChanged<String?> onDeliveryGroupChanged;
  final bool showHeader;
  final bool showFilters;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHeader)
          Row(
            children: [
              const Text(
                'Resultados',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: MotionForgeColors.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: MotionForgeColors.bgSurface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: MotionForgeColors.border),
                ),
                child: Text(
                  '$totalCount',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: MotionForgeColors.textSecondary,
                  ),
                ),
              ),
              const Spacer(),
              _ViewModeToggle(
                mode: viewMode,
                onChanged: onViewModeChanged,
              ),
            ],
          ),
        if (showHeader && showFilters) const SizedBox(height: 12),
        if (showFilters) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterPill(
                  label: 'Todos ($scopedTotal)',
                  selected: filter == MediaFilter.all,
                  onTap: () => onFilterChanged(MediaFilter.all),
                ),
                const SizedBox(width: 6),
                _FilterPill(
                  label: 'Vídeos ($videosCount)',
                  selected: filter == MediaFilter.video,
                  onTap: () => onFilterChanged(MediaFilter.video),
                ),
                const SizedBox(width: 6),
                _FilterPill(
                  label: 'Áudios ($audiosCount)',
                  selected: filter == MediaFilter.audio,
                  onTap: () => onFilterChanged(MediaFilter.audio),
                ),
                const SizedBox(width: 6),
                _FilterPill(
                  label: 'Favoritos ($favoritesCount)',
                  icon: Icons.star_rounded,
                  iconColor: const Color(0xFFFBBF24),
                  selected: filter == MediaFilter.favorites,
                  onTap: () => onFilterChanged(MediaFilter.favorites),
                ),
              ],
            ),
          ),
          if (deliveryGroups.length > 1) ...[
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterPill(
                    label: 'Todas as entregas',
                    selected: activeDeliveryGroup == null,
                    onTap: () => onDeliveryGroupChanged(null),
                  ),
                  for (final group in deliveryGroups) ...[
                    const SizedBox(width: 6),
                    _FilterPill(
                      label: group,
                      selected: activeDeliveryGroup == group,
                      onTap: () => onDeliveryGroupChanged(group),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }
}

/// Horizontal variation strip shown below the player stage.
class ResultsStrip extends StatelessWidget {
  const ResultsStrip({
    super.key,
    required this.items,
    required this.selectedId,
    required this.favoriteIds,
    required this.showDeliveryTags,
    required this.filter,
    required this.onSelect,
    required this.onToggleFavorite,
  });

  final List<MediaItem> items;
  final String selectedId;
  final Set<String> favoriteIds;
  final bool showDeliveryTags;
  final MediaFilter filter;
  final ValueChanged<MediaItem> onSelect;
  final ValueChanged<MediaItem> onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 120,
      child: items.isEmpty
          ? _EmptyFilterNotice(filter: filter)
          : ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final item = items[index];
                return MediaVariationCard(
                  item: item,
                  selected: item.id == selectedId,
                  isFavorite: favoriteIds.contains(item.id),
                  showDeliveryTag: showDeliveryTags,
                  onTap: () => onSelect(item),
                  onToggleFavorite: () => onToggleFavorite(item),
                );
              },
            ),
    );
  }
}

/// Full grid of generated media variations shown in Library view mode.
class ResultsLibraryGrid extends StatelessWidget {
  const ResultsLibraryGrid({
    super.key,
    required this.items,
    required this.selectedId,
    required this.favoriteIds,
    required this.showDeliveryTags,
    required this.filter,
    required this.onSelect,
    required this.onToggleFavorite,
  });

  final List<MediaItem> items;
  final String selectedId;
  final Set<String> favoriteIds;
  final bool showDeliveryTags;
  final MediaFilter filter;
  final ValueChanged<MediaItem> onSelect;
  final ValueChanged<MediaItem> onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return _EmptyFilterNotice(filter: filter);
    }

    return GridView.builder(
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 260,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: 142,
      ),
      itemBuilder: (context, index) {
        final item = items[index];
        return MediaVariationCard(
          item: item,
          selected: item.id == selectedId,
          isFavorite: favoriteIds.contains(item.id),
          showDeliveryTag: showDeliveryTags,
          isGridCard: true,
          onTap: () => onSelect(item),
          onToggleFavorite: () => onToggleFavorite(item),
        );
      },
    );
  }
}

/// Individual card representing a video or audio variation.
class MediaVariationCard extends StatelessWidget {
  const MediaVariationCard({
    super.key,
    required this.item,
    required this.selected,
    required this.isFavorite,
    required this.showDeliveryTag,
    required this.onTap,
    required this.onToggleFavorite,
    this.isGridCard = false,
  });

  final MediaItem item;
  final bool selected;
  final bool isFavorite;
  final bool showDeliveryTag;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;
  final bool isGridCard;

  @override
  Widget build(BuildContext context) {
    final isVideo = item.kind == MediaKind.video;
    final badgeText = isVideo
        ? (item.aspectRatioLabel ?? 'VÍDEO')
        : 'ÁUDIO';
    final badgeColor = isVideo
        ? MotionForgeColors.accent
        : MotionForgeColors.success;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        width: isGridCard ? null : 200,
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: selected
              ? MotionForgeColors.bgElevated
              : MotionForgeColors.bgSurface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? MotionForgeColors.accent
                : MotionForgeColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isVideo
                            ? MotionForgeColors.accentGlow
                            : const Color(0x2222C55E),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isVideo
                                ? Icons.videocam_outlined
                                : Icons.audiotrack,
                            size: 12,
                            color: badgeColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            badgeText,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: badgeColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    if (item.hasTimestamps)
                      const Padding(
                        padding: EdgeInsets.only(right: 4),
                        child: Tooltip(
                          message: 'Legendas sincronizadas',
                          child: Icon(
                            Icons.subtitles_outlined,
                            size: 13,
                            color: MotionForgeColors.textMuted,
                          ),
                        ),
                      ),
                    InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: onToggleFavorite,
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          isFavorite
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: 16,
                          color: isFavorite
                              ? const Color(0xFFFBBF24)
                              : MotionForgeColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
                if (showDeliveryTag) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: MotionForgeColors.bgBase,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: MotionForgeColors.border),
                    ),
                    child: Text(
                      item.deliveryGroup,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: MotionForgeColors.textSecondary,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: MotionForgeColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  formatMediaBytes(item.sizeBytes),
                  style: const TextStyle(
                    fontSize: 11,
                    color: MotionForgeColors.textMuted,
                  ),
                ),
              ],
            ),
            if (selected)
              const Positioned(
                right: 0,
                bottom: 0,
                child: Icon(
                  Icons.check_circle,
                  size: 16,
                  color: MotionForgeColors.accent,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _EmptyFilterNotice extends StatelessWidget {
  const _EmptyFilterNotice({required this.filter});

  final MediaFilter filter;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        filter == MediaFilter.favorites
            ? 'Nenhum favorito marcado ainda.'
            : 'Nenhum vídeo ou áudio nesta categoria.',
        style: const TextStyle(
          fontSize: 12,
          color: MotionForgeColors.textMuted,
        ),
      ),
    );
  }
}

class _ViewModeToggle extends StatelessWidget {
  const _ViewModeToggle({
    required this.mode,
    required this.onChanged,
  });

  final ResultsViewMode mode;
  final ValueChanged<ResultsViewMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: MotionForgeColors.bgSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: MotionForgeColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ViewModeButton(
            icon: Icons.smart_display_outlined,
            label: 'Player',
            selected: mode == ResultsViewMode.player,
            onTap: () => onChanged(ResultsViewMode.player),
          ),
          _ViewModeButton(
            icon: Icons.grid_view_rounded,
            label: 'Biblioteca',
            selected: mode == ResultsViewMode.library,
            onTap: () => onChanged(ResultsViewMode.library),
          ),
        ],
      ),
    );
  }
}

class _ViewModeButton extends StatelessWidget {
  const _ViewModeButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? MotionForgeColors.accentGlow : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected
                  ? MotionForgeColors.accent
                  : MotionForgeColors.textSecondary,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected
                    ? MotionForgeColors.textPrimary
                    : MotionForgeColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.iconColor,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected
              ? MotionForgeColors.accentGlow
              : MotionForgeColors.bgSurface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? MotionForgeColors.accent
                : MotionForgeColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 13,
                color: iconColor ?? MotionForgeColors.textSecondary,
              ),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected
                    ? MotionForgeColors.textPrimary
                    : MotionForgeColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
