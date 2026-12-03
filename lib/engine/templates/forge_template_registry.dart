import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../services/skill_config_parser.dart';
import '../forge_backgrounds.dart';
import '../forge_grid.dart';
import '../forge_palettes.dart';
import '../forge_scene_document.dart';
import '../forge_sfx_synth.dart';
import 'app_flow_template.dart';
import 'benchmark_template.dart';
import 'bento_hub_template.dart';
import 'brand_anchor_template.dart';
import 'bug_hunt_template.dart';
import 'commit_template.dart';
import 'custom_scene_renderer.dart';
import 'deploy_template.dart';
import 'halftone_reel_template.dart';
import 'iso_edge_template.dart';
import 'kinetic_cube_template.dart';
import 'saas_tour_template.dart';
import 'stack_compare_template.dart';

/// Render quality mode for preview drafts vs final production exports.
enum ForgeRenderMode {
  draft(fps: 24, badgeText: 'FORGE DRAFT'),
  finalRender(fps: 30, badgeText: null);

  const ForgeRenderMode({
    required this.fps,
    required this.badgeText,
  });

  final int fps;
  final String? badgeText;
}

typedef ForgeScenePaintFn = void Function(
  Canvas canvas,
  Size size,
  ForgeGrid grid,
  ForgePalette palette,
  ForgeSceneDocument scene,
  double t,
);

typedef ForgeSceneSfxFn = List<ForgeSfxEvent> Function(ForgeSceneDocument scene);

/// Metadata and rendering callbacks for a registered Motion Forge template.
class ForgeTemplateSpec {
  const ForgeTemplateSpec({
    required this.id,
    required this.name,
    required this.description,
    required this.defaultPalette,
    required this.defaultDurationSec,
    required this.defaultTextures,
    required this.paint,
    required this.buildSfxEvents,
  });

  final String id;
  final String name;
  final String description;
  final String defaultPalette;
  final double defaultDurationSec;
  final Map<String, bool> defaultTextures;
  final ForgeScenePaintFn paint;
  final ForgeSceneSfxFn buildSfxEvents;
}

/// Registry of all official Motion Forge templates + custom block renderer.
abstract final class ForgeTemplateRegistry {
  static final List<ForgeTemplateSpec> all = [
    ForgeTemplateSpec(
      id: 'benchmark',
      name: 'Benchmark',
      description: 'Terminal + p99 error squiggle + diff + odometer + barRace.',
      defaultPalette: BenchmarkTemplate.defaultPalette,
      defaultDurationSec: BenchmarkTemplate.defaultDuration,
      defaultTextures: BenchmarkTemplate.defaultTextures,
      paint: BenchmarkTemplate.paint,
      buildSfxEvents: BenchmarkTemplate.buildSfxEvents,
    ),
    ForgeTemplateSpec(
      id: 'commit',
      name: 'Commit',
      description: 'Papel técnico + grade + shutter + 3 passos git + resumo.',
      defaultPalette: CommitTemplate.defaultPalette,
      defaultDurationSec: CommitTemplate.defaultDuration,
      defaultTextures: CommitTemplate.defaultTextures,
      paint: CommitTemplate.paint,
      buildSfxEvents: CommitTemplate.buildSfxEvents,
    ),
    ForgeTemplateSpec(
      id: 'bug-hunt',
      name: 'Bug Hunt',
      description: 'Âmbar CRT + scramble ERROR + focus-pull + block-glitch + fix.',
      defaultPalette: BugHuntTemplate.defaultPalette,
      defaultDurationSec: BugHuntTemplate.defaultDuration,
      defaultTextures: BugHuntTemplate.defaultTextures,
      paint: BugHuntTemplate.paint,
      buildSfxEvents: BugHuntTemplate.buildSfxEvents,
    ),
    ForgeTemplateSpec(
      id: 'stack-compare',
      name: 'Stack Compare',
      description: 'Ciano split-screen A vs B + 4 critérios + pan-lock no vencedor.',
      defaultPalette: StackCompareTemplate.defaultPalette,
      defaultDurationSec: StackCompareTemplate.defaultDuration,
      defaultTextures: StackCompareTemplate.defaultTextures,
      paint: StackCompareTemplate.paint,
      buildSfxEvents: StackCompareTemplate.buildSfxEvents,
    ),
    ForgeTemplateSpec(
      id: 'deploy',
      name: 'Deploy',
      description: 'Fósforo dotGrid + v2.0 + changelog + pipeline bar + DEPLOYED.',
      defaultPalette: DeployTemplate.defaultPalette,
      defaultDurationSec: DeployTemplate.defaultDuration,
      defaultTextures: DeployTemplate.defaultTextures,
      paint: DeployTemplate.paint,
      buildSfxEvents: DeployTemplate.buildSfxEvents,
    ),
    ForgeTemplateSpec(
      id: 'brand-anchor',
      name: 'Brand Anchor Reel',
      description:
          'Logo travado no centro com cortes rítmicos e morph final para hero minimalista.',
      defaultPalette: BrandAnchorTemplate.defaultPalette,
      defaultDurationSec: BrandAnchorTemplate.defaultDuration,
      defaultTextures: BrandAnchorTemplate.defaultTextures,
      paint: BrandAnchorTemplate.paint,
      buildSfxEvents: BrandAnchorTemplate.buildSfxEvents,
    ),
    ForgeTemplateSpec(
      id: 'bento-hub',
      name: 'Bento Hub Expand',
      description:
          'Grade Bento modular com expansão Hero Morph, gráfico de linha com tooltip e isometria.',
      defaultPalette: BentoHubTemplate.defaultPalette,
      defaultDurationSec: BentoHubTemplate.defaultDuration,
      defaultTextures: BentoHubTemplate.defaultTextures,
      paint: BentoHubTemplate.paint,
      buildSfxEvents: BentoHubTemplate.buildSfxEvents,
    ),
    ForgeTemplateSpec(
      id: 'app-flow',
      name: 'App Flow Triptych',
      description:
          'Tríptico de telas mobile em 3D com digitação no keypad, slide-to-confirm e sucesso.',
      defaultPalette: AppFlowTemplate.defaultPalette,
      defaultDurationSec: AppFlowTemplate.defaultDuration,
      defaultTextures: AppFlowTemplate.defaultTextures,
      paint: AppFlowTemplate.paint,
      buildSfxEvents: AppFlowTemplate.buildSfxEvents,
    ),
    ForgeTemplateSpec(
      id: 'saas-tour',
      name: 'SaaS Macro Tour',
      description:
          'Câmera 2.5D/3D em estúdio percorrendo dashboard SaaS com KPIs, gráficos e AI chat.',
      defaultPalette: SaasTourTemplate.defaultPalette,
      defaultDurationSec: SaasTourTemplate.defaultDuration,
      defaultTextures: SaasTourTemplate.defaultTextures,
      paint: SaasTourTemplate.paint,
      buildSfxEvents: SaasTourTemplate.buildSfxEvents,
    ),
    ForgeTemplateSpec(
      id: 'kinetic-cube',
      name: 'Kinetic Cube 3D',
      description:
          'Pôster duotone brutalista com halftone, text scramble e giro de cubo 3D em perspectiva.',
      defaultPalette: KineticCubeTemplate.defaultPalette,
      defaultDurationSec: KineticCubeTemplate.defaultDuration,
      defaultTextures: KineticCubeTemplate.defaultTextures,
      paint: KineticCubeTemplate.paint,
      buildSfxEvents: KineticCubeTemplate.buildSfxEvents,
    ),
    ForgeTemplateSpec(
      id: 'iso-edge',
      name: 'Iso-Edge 3D',
      description:
          'Arquitetura dark tech com esfera halftone 3D, vista explodida isométrica e terminal.',
      defaultPalette: IsoEdgeTemplate.defaultPalette,
      defaultDurationSec: IsoEdgeTemplate.defaultDuration,
      defaultTextures: IsoEdgeTemplate.defaultTextures,
      paint: IsoEdgeTemplate.paint,
      buildSfxEvents: IsoEdgeTemplate.buildSfxEvents,
    ),
    ForgeTemplateSpec(
      id: 'halftone-reel',
      name: 'Halftone 1-Bit Reel',
      description:
          'Narrativa rítmica 1-bit dot-matrix com inversão de polaridade, hélice 3D e circuito PCB.',
      defaultPalette: HalftoneReelTemplate.defaultPalette,
      defaultDurationSec: HalftoneReelTemplate.defaultDuration,
      defaultTextures: HalftoneReelTemplate.defaultTextures,
      paint: HalftoneReelTemplate.paint,
      buildSfxEvents: HalftoneReelTemplate.buildSfxEvents,
    ),
    const ForgeTemplateSpec(
      id: 'custom',
      name: 'Custom Scene',
      description: 'Cena declarativa baseada em blocks[] do scene.json.',
      defaultPalette: CustomSceneRenderer.defaultPalette,
      defaultDurationSec: CustomSceneRenderer.defaultDuration,
      defaultTextures: ForgeThemeConfig.defaultTextures,
      paint: CustomSceneRenderer.paint,
      buildSfxEvents: CustomSceneRenderer.buildSfxEvents,
    ),
  ];

  static final Map<String, ForgeTemplateSpec> _byIdMap = {
    for (final spec in all) spec.id: spec,
  };

  /// Returns the [ForgeTemplateSpec] matching [id], or `null` if unknown.
  static ForgeTemplateSpec? byId(String id) => _byIdMap[id.trim()];

  /// Resolves a [ForgeTemplateSpec] for [id], falling back to `benchmark`.
  static ForgeTemplateSpec resolve(String id) =>
      byId(id) ?? _byIdMap['benchmark']!;
}

/// Top-level deterministic frame painter combining theme, scene, background, and draft stamp.
abstract final class ForgeFrameRenderer {
  /// Resolves the active [ForgeFormat] for [scene] and [theme].
  static ForgeFormat resolveFormat(
    ForgeSceneDocument scene,
    ForgeThemeConfig theme,
  ) {
    return ForgeFormat.fromString(scene.format ?? theme.format);
  }

  /// Resolves output pixel dimensions for [format] and [mode].
  static Size resolveSize(ForgeFormat format, ForgeRenderMode mode) {
    return mode == ForgeRenderMode.draft ? format.draftSize : format.baseSize;
  }

  /// Resolves timeline duration in seconds for [scene].
  static double resolveDurationSec(ForgeSceneDocument scene) {
    if (scene.duration != null && scene.duration! > 0) {
      return scene.duration!;
    }
    if (scene.template == 'custom' && scene.blocks.isNotEmpty) {
      var maxEnd = 0.0;
      for (final b in scene.blocks) {
        if (b.end > maxEnd) maxEnd = b.end;
      }
      if (maxEnd > 0) return maxEnd;
    }
    return ForgeTemplateRegistry.resolve(scene.template).defaultDurationSec;
  }

  /// Collects deterministic SFX events for [scene].
  static List<ForgeSfxEvent> buildSfxEvents(ForgeSceneDocument scene) {
    return ForgeTemplateRegistry.resolve(scene.template).buildSfxEvents(scene);
  }

  /// Resolves effective [ForgePalette] considering scene override and theme config.
  static ForgePalette resolvePalette(
    ForgeSceneDocument scene,
    ForgeThemeConfig theme,
  ) {
    final scenePaletteId = scene.palette;
    if (scenePaletteId != null && scenePaletteId != theme.palette) {
      return ForgePalettes.byId(scenePaletteId).copyWith(
        headingFont: theme.headingFont,
        monoFont: theme.monoFont,
      );
    }
    return ForgePalette.fromThemeConfig(theme);
  }

  /// Paints a complete frame at [timeSec] onto [canvas] with dimensions [size].
  static void paintFrame(
    Canvas canvas,
    Size size,
    double timeSec, {
    required ForgeSceneDocument scene,
    required ForgeThemeConfig theme,
    required ForgeRenderMode mode,
  }) {
    final spec = ForgeTemplateRegistry.resolve(scene.template);
    final format = resolveFormat(scene, theme);
    final grid = ForgeGrid.fromSize(size, format);
    final palette = resolvePalette(scene, theme);

    final mergedTextures = <String, bool>{
      ...spec.defaultTextures,
      ...theme.textures,
    };

    final clampedTime = math.max(0.0, timeSec);
    drawForgeBackground(
      canvas,
      size,
      clampedTime,
      palette,
      mergedTextures,
      scaleOverride: grid.scale,
    );
    spec.paint(canvas, size, grid, palette, scene, clampedTime);

    if (mode == ForgeRenderMode.draft) {
      _drawDraftStamp(canvas, size, grid, palette, mode.badgeText!);
    }
  }

  static void _drawDraftStamp(
    Canvas canvas,
    Size size,
    ForgeGrid grid,
    ForgePalette palette,
    String label,
  ) {
    final s = grid.scale;
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: palette.monoStyle(
          fontSize: 16.0 * s,
          fontWeight: FontWeight.w700,
          color: palette.muted,
          letterSpacing: 1.5 * s,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();

    final padX = 12.0 * s;
    final padY = 6.0 * s;
    final margin = 24.0 * s;
    final rect = Rect.fromLTWH(
      size.width - tp.width - padX * 2 - margin,
      margin,
      tp.width + padX * 2,
      tp.height + padY * 2,
    );

    canvas.drawRect(
      rect,
      Paint()..color = palette.bg.withValues(alpha: 0.78),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..color = palette.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, 1.2 * s),
    );
    tp.paint(canvas, Offset(rect.left + padX, rect.top + padY));
  }
}
