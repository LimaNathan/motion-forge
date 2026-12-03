import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../engine/forge_engine.dart';
import '../../../services/skill_config_parser.dart';
import '../../../theme/motion_forge_theme.dart';

/// Gallery of visual template cards shown when no `motion-forge.scene.json`
/// exists yet or when switching scene templates.
class TemplateGalleryView extends StatelessWidget {
  const TemplateGalleryView({
    super.key,
    required this.hasExistingScene,
    required this.activeDeliveryLabel,
    required this.selectedFormat,
    required this.onFormatChanged,
    required this.onSelectTemplate,
    required this.onGenerateWithAgent,
    this.onCancel,
  });

  final bool hasExistingScene;
  final String activeDeliveryLabel;
  final String selectedFormat;
  final ValueChanged<String> onFormatChanged;
  final ValueChanged<String> onSelectTemplate;
  final VoidCallback onGenerateWithAgent;
  final VoidCallback? onCancel;

  static const List<String> _galleryTemplateIds = [
    'benchmark',
    'commit',
    'bug-hunt',
    'stack-compare',
    'deploy',
    'brand-anchor',
    'bento-hub',
    'app-flow',
    'saas-tour',
    'kinetic-cube',
    'iso-edge',
    'halftone-reel',
  ];

  static const Map<String, double> _previewTimestamps = {
    'benchmark': 8.8,
    'commit': 3.2,
    'bug-hunt': 2.6,
    'stack-compare': 6.0,
    'deploy': 7.8,
    'brand-anchor': 8.5,
    'bento-hub': 1.8,
    'app-flow': 8.6,
    'saas-tour': 4.2,
    'kinetic-cube': 5.6,
    'iso-edge': 7.8,
    'halftone-reel': 6.4,
  };

  @override
  Widget build(BuildContext context) {
    final resolvedFormat = ForgeFormat.fromString(selectedFormat);

    return ColoredBox(
      color: MotionForgeColors.bgBase,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeaderCard(),
            const SizedBox(height: 16),
            _GalleryFormatBar(
              selectedFormat: resolvedFormat,
              onFormatChanged: onFormatChanged,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(
                  Icons.dashboard_customize_outlined,
                  size: 15,
                  color: MotionForgeColors.accent,
                ),
                const SizedBox(width: 7),
                const Text(
                  'Ou comece em 1 clique por um modelo visual',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: MotionForgeColors.textPrimary,
                  ),
                ),
                const Spacer(),
                Text(
                  'Entrega: $activeDeliveryLabel',
                  style: GoogleFonts.jetBrainsMono(
                    fontSize: 11,
                    color: MotionForgeColors.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final crossAxisCount = width >= 980
                    ? 5
                    : (width >= 680 ? 3 : (width >= 420 ? 2 : 1));
                const spacing = 12.0;
                final cardWidth =
                    (width - spacing * (crossAxisCount - 1)) / crossAxisCount;

                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    for (final templateId in _galleryTemplateIds)
                      SizedBox(
                        width: cardWidth,
                        child: _TemplatePreviewCard(
                          spec: ForgeTemplateRegistry.resolve(templateId),
                          format: resolvedFormat,
                          previewTimeSec:
                              _previewTimestamps[templateId] ?? 3.0,
                          onTap: () => onSelectTemplate(templateId),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: MotionForgeColors.bgSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: MotionForgeColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: MotionForgeColors.accentGlow,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: MotionForgeColors.accent.withValues(alpha: 0.45),
                  ),
                ),
                child: const Icon(
                  Icons.movie_creation_outlined,
                  size: 19,
                  color: MotionForgeColors.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasExistingScene
                          ? 'Escolha um novo modelo de cena (motion-forge.scene.json)'
                          : 'Nenhuma cena viva neste projeto (motion-forge.scene.json)',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: MotionForgeColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'Vídeos .mp4 antigos continuam disponíveis na aba Resultados. Aqui no Canvas você cria e edita a cena viva do vídeo com prévia em tempo real e exportação direta.',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: MotionForgeColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                key: const Key('gallery_generate_with_agent_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: MotionForgeColors.accent,
                  foregroundColor: MotionForgeColors.textPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 11,
                  ),
                ),
                onPressed: onGenerateWithAgent,
                icon: const Icon(Icons.auto_awesome_outlined, size: 17),
                label: const Text(
                  'Gerar cena com o Agente (Briefing)',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              if (hasExistingScene && onCancel != null)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: MotionForgeColors.textPrimary,
                    side: const BorderSide(
                      color: MotionForgeColors.borderStrong,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                  ),
                  onPressed: onCancel,
                  icon: const Icon(Icons.arrow_back_rounded, size: 16),
                  label: const Text('Voltar ao Estúdio'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GalleryFormatBar extends StatelessWidget {
  const _GalleryFormatBar({
    required this.selectedFormat,
    required this.onFormatChanged,
  });

  final ForgeFormat selectedFormat;
  final ValueChanged<String> onFormatChanged;

  static const List<({String id, String ratio, String label, IconData icon})>
  _options = [
    (
      id: 'vertical',
      ratio: '9:16',
      label: 'Reels / Shorts',
      icon: Icons.stay_current_portrait_outlined,
    ),
    (
      id: 'square',
      ratio: '1:1',
      label: 'Quadrado',
      icon: Icons.crop_square_rounded,
    ),
    (
      id: 'horizontal',
      ratio: '16:9',
      label: 'Horizontal',
      icon: Icons.stay_current_landscape_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: MotionForgeColors.bgSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: MotionForgeColors.border),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.aspect_ratio_rounded,
                size: 16,
                color: MotionForgeColors.accent,
              ),
              const SizedBox(width: 7),
              const Text(
                'Formato do Vídeo',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: MotionForgeColors.textPrimary,
                ),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: MotionForgeColors.bgBase,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: MotionForgeColors.border),
            ),
            child: Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final option in _options)
                  _GalleryFormatOption(
                    key: Key('gallery_format_${option.id}'),
                    ratio: option.ratio,
                    label: option.label,
                    icon: option.icon,
                    selected: selectedFormat.id == option.id,
                    onTap: () => onFormatChanged(option.id),
                  ),
              ],
            ),
          ),
          Text(
            '${selectedFormat.baseSize.width.round()}×${selectedFormat.baseSize.height.round()}',
            key: const Key('gallery_format_resolution'),
            style: GoogleFonts.jetBrainsMono(
              fontSize: 11.5,
              color: MotionForgeColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _GalleryFormatOption extends StatelessWidget {
  const _GalleryFormatOption({
    super.key,
    required this.ratio,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String ratio;
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(7),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? MotionForgeColors.accentGlow : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: selected ? MotionForgeColors.accent : Colors.transparent,
          ),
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
            const SizedBox(width: 6),
            Text(
              ratio,
              style: GoogleFonts.jetBrainsMono(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected
                    ? MotionForgeColors.textPrimary
                    : MotionForgeColors.textSecondary,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected
                    ? MotionForgeColors.textPrimary
                    : MotionForgeColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TemplatePreviewCard extends StatefulWidget {
  const _TemplatePreviewCard({
    required this.spec,
    required this.format,
    required this.previewTimeSec,
    required this.onTap,
  });

  final ForgeTemplateSpec spec;
  final ForgeFormat format;
  final double previewTimeSec;
  final VoidCallback onTap;

  @override
  State<_TemplatePreviewCard> createState() => _TemplatePreviewCardState();
}

class _TemplatePreviewCardState extends State<_TemplatePreviewCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
    final format = widget.format;
    final scene = ForgeSceneDocument.forTemplate(
      spec.id,
    ).copyWith(format: format.id);
    final theme = ForgeThemeConfig(
      template: spec.id,
      format: format.id,
      textures: spec.defaultTextures,
    ).applyPalettePreset(spec.defaultPalette);
    final preset =
        ForgeThemeConfig.presets[spec.defaultPalette] ??
        ForgeThemeConfig.presets['fosforo']!;
    final bgColor = parseHexColor(preset.background, MotionForgeColors.bgBase);
    final accentColor = parseHexColor(preset.accent, MotionForgeColors.accent);
    final aspectRatio = format.baseSize.width / format.baseSize.height;
    final resolutionLabel =
        '${format.baseSize.width.round()}×${format.baseSize.height.round()}';

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: InkWell(
        key: Key('template_card_${spec.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _hovered
                ? MotionForgeColors.bgElevated
                : MotionForgeColors.bgSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _hovered
                  ? MotionForgeColors.accent
                  : MotionForgeColors.borderStrong,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 188,
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: MotionForgeColors.bgBase,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: MotionForgeColors.border),
                ),
                child: Center(
                  child: AspectRatio(
                    aspectRatio: aspectRatio,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: _TemplateThumbnailPainter(
                            scene: scene,
                            theme: theme,
                            timeSec: widget.previewTimeSec,
                          ),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      spec.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: MotionForgeColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: MotionForgeColors.bgBase,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: MotionForgeColors.border),
                    ),
                    child: Text(
                      '${spec.defaultDurationSec.round()}s',
                      style: GoogleFonts.jetBrainsMono(
                        fontSize: 10.5,
                        color: MotionForgeColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: bgColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: accentColor, width: 1.8),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      preset.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: MotionForgeColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: MotionForgeColors.bgBase,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: MotionForgeColors.border),
                    ),
                    child: Text(
                      resolutionLabel,
                      style: GoogleFonts.jetBrainsMono(
                        fontSize: 9.5,
                        color: MotionForgeColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                spec.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: MotionForgeColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TemplateThumbnailPainter extends CustomPainter {
  const _TemplateThumbnailPainter({
    required this.scene,
    required this.theme,
    required this.timeSec,
  });

  final ForgeSceneDocument scene;
  final ForgeThemeConfig theme;
  final double timeSec;

  @override
  void paint(Canvas canvas, Size size) {
    ForgeFrameRenderer.paintFrame(
      canvas,
      size,
      timeSec,
      scene: scene,
      theme: theme,
      mode: ForgeRenderMode.finalRender,
    );
  }

  @override
  bool shouldRepaint(covariant _TemplateThumbnailPainter oldDelegate) {
    return oldDelegate.scene != scene ||
        oldDelegate.theme != theme ||
        oldDelegate.timeSec != timeSec;
  }
}
