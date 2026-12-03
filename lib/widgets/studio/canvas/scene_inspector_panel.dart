import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../engine/forge_engine.dart';
import '../../../models/delivery_context.dart';
import '../../../models/project_session.dart';
import '../../../services/skill_config_parser.dart';
import '../../../theme/motion_forge_theme.dart';
import '../adjustments/adjustment_widgets.dart';
import '../adjustments/voice_adjustments_section.dart';

/// Compact live inspector tabs inside [SceneInspectorPanel].
enum InspectorSubTab { scene, visual, sound, voice }

/// Side-by-side live inspector panel for editing scene texts, theme/motion,
/// sound mixing, and Edge-TTS voiceover inside the Canvas Live Studio.
class SceneInspectorPanel extends StatefulWidget {
  const SceneInspectorPanel({
    super.key,
    required this.session,
    required this.delivery,
    required this.scene,
    required this.theme,
    required this.sound,
    required this.onSceneChanged,
    required this.onThemeChanged,
    required this.onSoundChanged,
    required this.onChangeTemplate,
    required this.onAskAgentAdjust,
    this.isSavingScene = false,
    this.isSavingTheme = false,
    this.isSavingSound = false,
  });

  final ProjectSession session;
  final DeliveryContext? delivery;
  final ForgeSceneDocument scene;
  final ForgeThemeConfig theme;
  final ForgeSoundConfig sound;
  final ValueChanged<ForgeSceneDocument> onSceneChanged;
  final ValueChanged<ForgeThemeConfig> onThemeChanged;
  final ValueChanged<ForgeSoundConfig> onSoundChanged;
  final VoidCallback onChangeTemplate;
  final VoidCallback onAskAgentAdjust;
  final bool isSavingScene;
  final bool isSavingTheme;
  final bool isSavingSound;

  @override
  State<SceneInspectorPanel> createState() => _SceneInspectorPanelState();
}

class _SceneInspectorPanelState extends State<SceneInspectorPanel> {
  static const List<(String, String)> _textureLabels = [
    ('dotGrid', 'Grade pontilhada (dotGrid)'),
    ('scanlines', 'Linhas de varredura (scanlines)'),
    ('filmNoise', 'Granulação (filmNoise)'),
    ('crtVignette', 'Vinheta CRT (crtVignette)'),
    ('gridPulse', 'Pulso da grade (gridPulse)'),
  ];

  static const List<(String, String)> _sfxToggleLabels = [
    ('keyClick', 'Clique de tecla (keyClick)'),
    ('terminalBeep', 'Bipe de terminal (terminalBeep)'),
    ('relayTick', 'Pulso de relé (relayTick)'),
    ('glitchBurst', 'Pulso glitch (glitchBurst)'),
  ];

  InspectorSubTab _subTab = InspectorSubTab.scene;

  void _updateSceneData(String key, dynamic value) {
    final nextData = Map<String, dynamic>.from(widget.scene.data);
    nextData[key] = value;
    widget.onSceneChanged(
      widget.scene.copyWith(data: Map<String, dynamic>.unmodifiable(nextData)),
    );
  }

  void _updateSceneDataMap(Map<String, dynamic> patch) {
    final nextData = Map<String, dynamic>.from(widget.scene.data)
      ..addAll(patch);
    widget.onSceneChanged(
      widget.scene.copyWith(data: Map<String, dynamic>.unmodifiable(nextData)),
    );
  }

  void _updateFormat(String nextFormat) {
    final resolved = ForgeFormat.fromString(nextFormat);
    final nextPreview = Map<String, dynamic>.from(widget.theme.preview);
    nextPreview['width'] = resolved.draftSize.width.round();
    nextPreview['height'] = resolved.draftSize.height.round();
    widget.onThemeChanged(
      widget.theme.copyWith(
        format: resolved.id,
        preview: Map<String, dynamic>.unmodifiable(nextPreview),
      ),
    );
  }

  void _updateTexture(String key, bool value) {
    final nextTextures = Map<String, bool>.from(widget.theme.textures);
    nextTextures[key] = value;
    widget.onThemeChanged(
      widget.theme.copyWith(
        textures: Map<String, bool>.unmodifiable(nextTextures),
      ),
    );
  }

  void _updateMotion(String key, dynamic value) {
    final nextMotion = Map<String, dynamic>.from(widget.theme.motion);
    nextMotion[key] = value;
    widget.onThemeChanged(
      widget.theme.copyWith(
        motion: Map<String, dynamic>.unmodifiable(nextMotion),
      ),
    );
  }

  void _updateSfxToggle(String key, bool value) {
    final nextToggles = Map<String, bool>.from(widget.sound.sfxToggles);
    nextToggles[key] = value;
    widget.onSoundChanged(
      widget.sound.copyWith(
        sfxToggles: Map<String, bool>.unmodifiable(nextToggles),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: MotionForgeColors.bgSurface,
      child: Column(
        children: [
          _buildMicroTabsHeader(),
          Expanded(
            child: IndexedStack(
              index: _subTab.index,
              children: [
                _buildSceneTab(),
                _buildVisualTab(),
                _buildSoundTab(),
                VoiceAdjustmentsSection(
                  session: widget.session,
                  delivery: widget.delivery,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMicroTabsHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: const BoxDecoration(
        color: MotionForgeColors.bgBase,
        border: Border(
          bottom: BorderSide(color: MotionForgeColors.border),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: _MicroTabButton(
              key: const Key('inspector_tab_scene'),
              icon: Icons.movie_filter_outlined,
              label: 'Cena',
              selected: _subTab == InspectorSubTab.scene,
              onTap: () => setState(() => _subTab = InspectorSubTab.scene),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _MicroTabButton(
              key: const Key('inspector_tab_visual'),
              icon: Icons.palette_outlined,
              label: 'Visual',
              selected: _subTab == InspectorSubTab.visual,
              onTap: () => setState(() => _subTab = InspectorSubTab.visual),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _MicroTabButton(
              key: const Key('inspector_tab_sound'),
              icon: Icons.graphic_eq,
              label: 'Som',
              selected: _subTab == InspectorSubTab.sound,
              onTap: () => setState(() => _subTab = InspectorSubTab.sound),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _MicroTabButton(
              key: const Key('inspector_tab_voice'),
              icon: Icons.mic_none,
              label: 'Voz',
              selected: _subTab == InspectorSubTab.voice,
              onTap: () => setState(() => _subTab = InspectorSubTab.voice),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSceneTab() {
    final spec = ForgeTemplateRegistry.resolve(widget.scene.template);
    final durationSec = ForgeFrameRenderer.resolveDurationSec(widget.scene);
    final defaults = ForgeSceneDocument.forTemplate(widget.scene.template).data;
    final data = <String, dynamic>{...defaults, ...widget.scene.data};

    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: MotionForgeColors.bgBase,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: MotionForgeColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        spec.name,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: MotionForgeColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.isSavingScene
                            ? 'Salvando motion-forge.scene.json...'
                            : '${durationSec.toStringAsFixed(1)}s · ao vivo',
                        style: GoogleFonts.jetBrainsMono(
                          fontSize: 10.5,
                          color: widget.isSavingScene
                              ? MotionForgeColors.accent
                              : MotionForgeColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: MotionForgeColors.textPrimary,
                    side: const BorderSide(
                      color: MotionForgeColors.borderStrong,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: const Size(0, 30),
                    textStyle: const TextStyle(fontSize: 11.5),
                  ),
                  onPressed: widget.onChangeTemplate,
                  child: const Text('Trocar modelo'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ..._buildTemplateSceneFields(widget.scene.template, data),
        ],
      ),
    );
  }

  List<Widget> _buildTemplateSceneFields(
    String templateId,
    Map<String, dynamic> data,
  ) {
    switch (templateId) {
      case 'benchmark':
        return _buildBenchmarkFields(data);
      case 'commit':
        return _buildCommitFields(data);
      case 'bug-hunt':
        return _buildBugHuntFields(data);
      case 'stack-compare':
        return _buildStackCompareFields(data);
      case 'deploy':
        return _buildDeployFields(data);
      case 'brand-anchor':
        return _buildBrandAnchorFields(data);
      case 'bento-hub':
        return _buildBentoHubFields(data);
      case 'app-flow':
        return _buildAppFlowFields(data);
      case 'saas-tour':
        return _buildSaasTourFields(data);
      case 'kinetic-cube':
        return _buildKineticCubeFields(data);
      case 'iso-edge':
        return _buildIsoEdgeFields(data);
      case 'halftone-reel':
        return _buildHalftoneReelFields(data);
      case 'custom':
      default:
        return _buildCustomFields(data);
    }
  }

  List<Widget> _buildBenchmarkFields(Map<String, dynamic> data) {
    final beforeMs = (data['beforeMs'] as num?)?.round() ?? 840;
    final afterMs = (data['afterMs'] as num?)?.round() ?? 38;
    final errorMetric =
        (data['errorLabel'] as String?) ??
        (data['errorMetric'] as String?) ??
        'p99 840ms';

    void updateNumericMetric({int? nextBefore, int? nextAfter}) {
      final resolvedBefore = nextBefore ?? beforeMs;
      final resolvedAfter = nextAfter ?? afterMs;
      final rawBars = data['bars'];
      final updatedBars = <Map<String, dynamic>>[];
      if (rawBars is List && rawBars.length >= 2) {
        for (var i = 0; i < rawBars.length; i++) {
          final item = rawBars[i] is Map
              ? Map<String, dynamic>.from(rawBars[i] as Map)
              : <String, dynamic>{};
          if (i == 0) {
            item['value'] = resolvedBefore;
            item['valueText'] = '${resolvedBefore}ms';
          } else if (i == 1) {
            item['value'] = resolvedAfter;
            item['valueText'] = '${resolvedAfter}ms';
          }
          updatedBars.add(item);
        }
      }
      _updateSceneDataMap({
        'beforeMs': resolvedBefore,
        'afterMs': resolvedAfter,
        if (updatedBars.isNotEmpty) 'bars': updatedBars,
      });
    }

    return [
      _LiveTextField(
        fieldKey: const Key('scene_field_tag'),
        label: 'Tag superior',
        value: (data['tag'] as String?) ?? '',
        onChanged: (v) => _updateSceneData('tag', v),
      ),
      const SizedBox(height: 10),
      _LiveTextField(
        fieldKey: const Key('scene_field_command'),
        label: 'Comando do terminal',
        value: (data['command'] as String?) ?? '',
        mono: true,
        onChanged: (v) => _updateSceneData('command', v),
      ),
      const SizedBox(height: 10),
      _LiveTextField(
        fieldKey: const Key('scene_field_errorLabel'),
        label: 'Métrica de erro (Ato 1)',
        value: errorMetric,
        onChanged: (v) => _updateSceneData('errorLabel', v),
      ),
      const SizedBox(height: 10),
      _LiveTextField(
        fieldKey: const Key('scene_field_diffTitle'),
        label: 'Arquivo do diff',
        value: (data['diffTitle'] as String?) ?? '',
        mono: true,
        onChanged: (v) => _updateSceneData('diffTitle', v),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: _LiveTextField(
              fieldKey: const Key('scene_field_beforeMs'),
              label: 'Antes (ms)',
              value: beforeMs.toString(),
              mono: true,
              keyboardType: TextInputType.number,
              onChanged: (v) {
                final parsed = int.tryParse(v.trim());
                if (parsed != null && parsed >= 0) {
                  updateNumericMetric(nextBefore: parsed);
                }
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _LiveTextField(
              fieldKey: const Key('scene_field_afterMs'),
              label: 'Depois (ms)',
              value: afterMs.toString(),
              mono: true,
              keyboardType: TextInputType.number,
              onChanged: (v) {
                final parsed = int.tryParse(v.trim());
                if (parsed != null && parsed >= 0) {
                  updateNumericMetric(nextAfter: parsed);
                }
              },
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      _LiveTextField(
        fieldKey: const Key('scene_field_deltaLabel'),
        label: 'Delta / Badge',
        value: (data['deltaLabel'] as String?) ?? '',
        onChanged: (v) => _updateSceneData('deltaLabel', v),
      ),
      const SizedBox(height: 10),
      _LiveTextField(
        fieldKey: const Key('scene_field_cta'),
        label: 'CTA final',
        value: (data['cta'] as String?) ?? '',
        mono: true,
        onChanged: (v) => _updateSceneData('cta', v),
      ),
    ];
  }

  List<Widget> _buildCommitFields(Map<String, dynamic> data) {
    final rawSteps = data['steps'];
    final steps = rawSteps is List
        ? rawSteps
              .whereType<Map>()
              .map((m) => Map<String, dynamic>.from(m))
              .toList()
        : <Map<String, dynamic>>[];

    void updateStep(int index, String key, String value) {
      final updated = steps.map((s) => Map<String, dynamic>.from(s)).toList();
      if (index < 0 || index >= updated.length) return;
      updated[index][key] = value;
      _updateSceneData('steps', updated);
    }

    return [
      _LiveTextField(
        fieldKey: const Key('scene_field_tag'),
        label: 'Tag superior',
        value: (data['tag'] as String?) ?? '',
        onChanged: (v) => _updateSceneData('tag', v),
      ),
      const SizedBox(height: 10),
      _LiveTextField(
        fieldKey: const Key('scene_field_title'),
        label: 'Headline / Título',
        value: (data['title'] as String?) ?? '',
        maxLines: 3,
        onChanged: (v) => _updateSceneData('title', v),
      ),
      const SizedBox(height: 10),
      _LiveTextField(
        fieldKey: const Key('scene_field_summaryTitle'),
        label: 'Título do resumo final',
        value: (data['summaryTitle'] as String?) ?? '',
        onChanged: (v) => _updateSceneData('summaryTitle', v),
      ),
      const SizedBox(height: 14),
      const Text(
        'Passos Git',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: MotionForgeColors.textSecondary,
        ),
      ),
      const SizedBox(height: 8),
      for (var i = 0; i < steps.length; i++) ...[
        Container(
          padding: const EdgeInsets.all(10),
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: MotionForgeColors.bgBase,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: MotionForgeColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Passo ${(steps[i]['num'] as String?) ?? '0${i + 1}'}',
                style: GoogleFonts.jetBrainsMono(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: MotionForgeColors.accent,
                ),
              ),
              const SizedBox(height: 8),
              _LiveTextField(
                fieldKey: Key('scene_step_${i}_command'),
                label: 'Comando',
                value: (steps[i]['command'] as String?) ?? '',
                mono: true,
                onChanged: (v) => updateStep(i, 'command', v),
              ),
              const SizedBox(height: 8),
              _LiveTextField(
                fieldKey: Key('scene_step_${i}_desc'),
                label: 'Descrição',
                value: (steps[i]['desc'] as String?) ?? '',
                maxLines: 2,
                onChanged: (v) => updateStep(i, 'desc', v),
              ),
            ],
          ),
        ),
      ],
    ];
  }

  List<Widget> _buildBugHuntFields(Map<String, dynamic> data) {
    final focusLine = (data['focusLine'] as num?)?.round() ?? 5;
    return [
      _LiveTextField(
        fieldKey: const Key('scene_field_tag'),
        label: 'Tag superior',
        value: (data['tag'] as String?) ?? '',
        onChanged: (v) => _updateSceneData('tag', v),
      ),
      const SizedBox(height: 10),
      _LiveTextField(
        fieldKey: const Key('scene_field_headline'),
        label: 'Palavra de erro (Headline)',
        value: (data['headline'] as String?) ?? '',
        onChanged: (v) => _updateSceneData('headline', v),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            flex: 2,
            child: _LiveTextField(
              fieldKey: const Key('scene_field_bugBadge'),
              label: 'Rótulo do bug',
              value: (data['bugBadge'] as String?) ?? '',
              onChanged: (v) => _updateSceneData('bugBadge', v),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _LiveTextField(
              fieldKey: const Key('scene_field_focusLine'),
              label: 'Linha foco',
              value: focusLine.toString(),
              mono: true,
              keyboardType: TextInputType.number,
              onChanged: (v) {
                final parsed = int.tryParse(v.trim());
                if (parsed != null && parsed >= 1) {
                  _updateSceneData('focusLine', parsed);
                }
              },
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      _LiveTextField(
        fieldKey: const Key('scene_field_fixedLine'),
        label: 'Linha corrigida',
        value: (data['fixedLine'] as String?) ?? '',
        mono: true,
        onChanged: (v) => _updateSceneData('fixedLine', v),
      ),
      const SizedBox(height: 10),
      _LiveTextField(
        fieldKey: const Key('scene_field_testsBadge'),
        label: 'Badge de testes',
        value: (data['testsBadge'] as String?) ?? '',
        onChanged: (v) => _updateSceneData('testsBadge', v),
      ),
      const SizedBox(height: 10),
      _LiveTextField(
        fieldKey: const Key('scene_field_closing'),
        label: 'Encerramento (Outro)',
        value: (data['closing'] as String?) ?? '',
        onChanged: (v) => _updateSceneData('closing', v),
      ),
    ];
  }

  List<Widget> _buildStackCompareFields(Map<String, dynamic> data) {
    final winner = (data['winner'] as String?) ?? 'right';
    return [
      _LiveTextField(
        fieldKey: const Key('scene_field_tag'),
        label: 'Tag superior',
        value: (data['tag'] as String?) ?? '',
        onChanged: (v) => _updateSceneData('tag', v),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: _LiveTextField(
              fieldKey: const Key('scene_field_leftName'),
              label: 'Lado A (Esquerda)',
              value: (data['leftName'] as String?) ?? '',
              onChanged: (v) => _updateSceneData('leftName', v),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _LiveTextField(
              fieldKey: const Key('scene_field_rightName'),
              label: 'Lado B (Direita)',
              value: (data['rightName'] as String?) ?? '',
              onChanged: (v) => _updateSceneData('rightName', v),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      AdjustmentLabeledField(
        label: 'Vencedor em destaque',
        child: Row(
          children: [
            Expanded(
              child: _FormatChip(
                label: (data['leftName'] as String?) ?? 'A',
                selected: winner == 'left',
                onTap: () => _updateSceneData('winner', 'left'),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _FormatChip(
                label: (data['rightName'] as String?) ?? 'B',
                selected: winner != 'left',
                onTap: () => _updateSceneData('winner', 'right'),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      _LiveTextField(
        fieldKey: const Key('scene_field_recommendation'),
        label: 'Veredito / Recomendação',
        value: (data['recommendation'] as String?) ?? '',
        maxLines: 2,
        onChanged: (v) => _updateSceneData('recommendation', v),
      ),
      const SizedBox(height: 10),
      _LiveTextField(
        fieldKey: const Key('scene_field_cta'),
        label: 'CTA final',
        value: (data['cta'] as String?) ?? '',
        mono: true,
        onChanged: (v) => _updateSceneData('cta', v),
      ),
    ];
  }

  List<Widget> _buildDeployFields(Map<String, dynamic> data) {
    final major = (data['versionMajor'] as num?)?.round() ?? 2;
    final minor = (data['versionMinor'] as num?)?.round() ?? 0;
    final changelogRaw = data['changelog'];
    final changelog = changelogRaw is List
        ? changelogRaw.map((e) => e.toString()).toList()
        : const <String>[];

    return [
      _LiveTextField(
        fieldKey: const Key('scene_field_tag'),
        label: 'Tag superior',
        value: (data['tag'] as String?) ?? '',
        onChanged: (v) => _updateSceneData('tag', v),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: _LiveTextField(
              fieldKey: const Key('scene_field_versionMajor'),
              label: 'Versão Major',
              value: major.toString(),
              mono: true,
              keyboardType: TextInputType.number,
              onChanged: (v) {
                final parsed = int.tryParse(v.trim());
                if (parsed != null && parsed >= 0) {
                  _updateSceneData('versionMajor', parsed);
                }
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _LiveTextField(
              fieldKey: const Key('scene_field_versionMinor'),
              label: 'Versão Minor',
              value: minor.toString(),
              mono: true,
              keyboardType: TextInputType.number,
              onChanged: (v) {
                final parsed = int.tryParse(v.trim());
                if (parsed != null && parsed >= 0) {
                  _updateSceneData('versionMinor', parsed);
                }
              },
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      _LiveTextField(
        fieldKey: const Key('scene_field_status'),
        label: 'Rótulo de deploy',
        value: (data['status'] as String?) ?? '',
        onChanged: (v) => _updateSceneData('status', v),
      ),
      const SizedBox(height: 10),
      _LiveTextField(
        fieldKey: const Key('scene_field_cta'),
        label: 'Comando de instalação (CTA)',
        value: (data['cta'] as String?) ?? '',
        mono: true,
        onChanged: (v) => _updateSceneData('cta', v),
      ),
      const SizedBox(height: 10),
      _LiveTextField(
        fieldKey: const Key('scene_field_changelog'),
        label: 'Itens do Changelog (1 por linha)',
        value: changelog.join('\n'),
        maxLines: 4,
        onChanged: (v) {
          final lines = v
              .split('\n')
              .map((line) => line.trim())
              .where((line) => line.isNotEmpty)
              .toList();
          _updateSceneData('changelog', lines);
        },
      ),
    ];
  }

  Widget _strField(
    Map<String, dynamic> data,
    String key,
    String label, {
    String fallback = '',
    bool mono = false,
    int maxLines = 1,
  }) {
    return _LiveTextField(
      fieldKey: Key('scene_field_$key'),
      label: label,
      value: (data[key] as String?) ?? fallback,
      mono: mono,
      maxLines: maxLines,
      onChanged: (v) => _updateSceneData(key, v),
    );
  }

  Widget _strListField(
    Map<String, dynamic> data,
    String key,
    String label, {
    List<String> fallback = const [],
    int maxLines = 3,
    bool mono = false,
  }) {
    final raw = data[key];
    final items = raw is List
        ? raw.map((e) => e.toString()).toList()
        : fallback;
    return _LiveTextField(
      fieldKey: Key('scene_field_$key'),
      label: label,
      value: items.join('\n'),
      mono: mono,
      maxLines: maxLines,
      onChanged: (v) {
        final lines = v
            .split('\n')
            .map((line) => line.trim())
            .where((line) => line.isNotEmpty)
            .toList();
        _updateSceneData(key, lines);
      },
    );
  }

  List<Widget> _spacedFields(List<Widget> fields) {
    return [
      for (var i = 0; i < fields.length; i++) ...[
        if (i > 0) const SizedBox(height: 10),
        fields[i],
      ],
    ];
  }

  List<Widget> _buildBrandAnchorFields(Map<String, dynamic> data) {
    return _spacedFields([
      Row(
        children: [
          Expanded(
            flex: 2,
            child: _strField(data, 'brand', 'Marca', fallback: 'coreAI'),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _strField(
              data,
              'monogram',
              'Monograma',
              fallback: 'C',
              mono: true,
            ),
          ),
        ],
      ),
      _strField(
        data,
        'tagline',
        'Tagline',
        fallback: 'design beyond imagination',
      ),
      _strField(
        data,
        'url',
        'URL',
        fallback: 'www.core.ai.io',
        mono: true,
      ),
      _strField(
        data,
        'headline',
        'Headline',
        fallback: 'Turn every\nsignal into\naction.',
        maxLines: 3,
      ),
      _strListField(
        data,
        'steps',
        'Passos do pipeline (1 por linha)',
        fallback: const [
          'choose_template',
          'setup_scene',
          'generate_3d_object...',
        ],
        mono: true,
      ),
      _strListField(
        data,
        'verbs',
        'Verbos de ação (1 por linha)',
        fallback: const ['Create', 'Animate', 'Run'],
      ),
      _strField(
        data,
        'cta',
        'CTA final',
        fallback: 'Start free ->',
        mono: true,
      ),
    ]);
  }

  List<Widget> _buildBentoHubFields(Map<String, dynamic> data) {
    const defaultFeed = [
      {'title': 'Cloud Cluster', 'sub': 'Today, 09:42', 'value': r'-$59.99'},
      {'title': 'Stripe Payout', 'sub': 'Today, 08:15', 'value': r'$187.50'},
      {'title': 'API Credits', 'sub': 'Jun 28, 10:22', 'value': r'$24.00'},
    ];
    final rawFeed = data['feedItems'];
    final feedItems = rawFeed is List && rawFeed.isNotEmpty
        ? rawFeed
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList()
        : defaultFeed.map((m) => Map<String, dynamic>.from(m)).toList();

    void updateFeedItem(int index, String key, String value) {
      final updated =
          feedItems.map((item) => Map<String, dynamic>.from(item)).toList();
      if (index < 0 || index >= updated.length) return;
      updated[index][key] = value;
      _updateSceneData('feedItems', updated);
    }

    return [
      ..._spacedFields([
        _strField(data, 'brand', 'Marca', fallback: 'AURA PAY'),
        _strField(
          data,
          'headline',
          'Headline',
          fallback: 'Modern Tools\nfor Modern\nFinance',
          maxLines: 3,
        ),
        Row(
          children: [
            Expanded(
              child: _strField(
                data,
                'kpiValue',
                'KPI principal',
                fallback: r'$2,463.48',
                mono: true,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _strField(
                data,
                'kpiDelta',
                'Delta do KPI',
                fallback: '↗ 1.34% this month',
              ),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: _strField(
                data,
                'tooltipValue',
                'Valor do tooltip',
                fallback: r'$854.32',
                mono: true,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _strField(
                data,
                'tooltipBadge',
                'Badge do tooltip',
                fallback: '↗ 1.32%',
              ),
            ),
          ],
        ),
        _strField(
          data,
          'tooltipSub',
          'Subtítulo do tooltip',
          fallback: 'for April 2026',
        ),
        _strField(data, 'cta', 'CTA final', fallback: 'Learn More →', mono: true),
      ]),
      const SizedBox(height: 14),
      const Text(
        'Itens do Feed',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: MotionForgeColors.textSecondary,
        ),
      ),
      const SizedBox(height: 8),
      for (var i = 0; i < feedItems.length; i++)
        Container(
          padding: const EdgeInsets.all(10),
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: MotionForgeColors.bgBase,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: MotionForgeColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Item 0${i + 1}',
                style: GoogleFonts.jetBrainsMono(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: MotionForgeColors.accent,
                ),
              ),
              const SizedBox(height: 8),
              _LiveTextField(
                fieldKey: Key('scene_feed_${i}_title'),
                label: 'Título',
                value: (feedItems[i]['title'] as String?) ?? '',
                onChanged: (v) => updateFeedItem(i, 'title', v),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _LiveTextField(
                      fieldKey: Key('scene_feed_${i}_sub'),
                      label: 'Subtítulo',
                      value: (feedItems[i]['sub'] as String?) ?? '',
                      onChanged: (v) => updateFeedItem(i, 'sub', v),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _LiveTextField(
                      fieldKey: Key('scene_feed_${i}_value'),
                      label: 'Valor',
                      value: (feedItems[i]['value'] as String?) ?? '',
                      mono: true,
                      onChanged: (v) => updateFeedItem(i, 'value', v),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
    ];
  }

  List<Widget> _buildAppFlowFields(Map<String, dynamic> data) {
    return _spacedFields([
      _strField(
        data,
        'appName',
        'Nome do app / conta',
        fallback: 'Checking',
      ),
      Row(
        children: [
          Expanded(
            child: _strField(
              data,
              'balanceLabel',
              'Rótulo do saldo',
              fallback: 'Balance',
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _strField(
              data,
              'balanceValue',
              'Saldo',
              fallback: r'$2,879.60',
              mono: true,
            ),
          ),
        ],
      ),
      Row(
        children: [
          Expanded(
            child: _strField(
              data,
              'actionTitle',
              'Título da ação',
              fallback: 'Add Funds',
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _strField(
              data,
              'amountValue',
              'Valor digitado',
              fallback: r'$3,231.00',
              mono: true,
            ),
          ),
        ],
      ),
      _strField(
        data,
        'sliderLabel',
        'Texto do slider',
        fallback: 'Slide to confirm',
      ),
      _strField(
        data,
        'successTitle',
        'Título de sucesso',
        fallback: 'Deposit successful',
      ),
      _strField(
        data,
        'successSub',
        'Subtítulo de sucesso',
        fallback: 'Added to Checking ***2344',
      ),
    ]);
  }

  List<Widget> _buildSaasTourFields(Map<String, dynamic> data) {
    return _spacedFields([
      Row(
        children: [
          Expanded(
            child: _strField(
              data,
              'productName',
              'Produto',
              fallback: 'MindBridge',
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _strField(
              data,
              'greeting',
              'Saudação',
              fallback: 'Hello, Workspace!',
            ),
          ),
        ],
      ),
      Row(
        children: [
          Expanded(
            child: _strField(
              data,
              'kpi1Label',
              'KPI 1 rótulo',
              fallback: 'Spend MTD',
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _strField(
              data,
              'kpi1Value',
              'KPI 1 valor',
              fallback: r'$94.76',
              mono: true,
            ),
          ),
        ],
      ),
      Row(
        children: [
          Expanded(
            child: _strField(
              data,
              'kpi2Label',
              'KPI 2 rótulo',
              fallback: 'Requests',
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _strField(
              data,
              'kpi2Value',
              'KPI 2 valor',
              fallback: '1.89M',
              mono: true,
            ),
          ),
        ],
      ),
      _strField(
        data,
        'chartTitle',
        'Título do gráfico',
        fallback: 'Requests over time',
      ),
      _strField(
        data,
        'chatPrompt',
        'Prompt do Copilot',
        fallback: 'What is the latest latency spike?',
        maxLines: 2,
      ),
      _strField(
        data,
        'chatReply',
        'Resposta do Copilot',
        fallback: 'P95 dropped 42% after edge caching.',
        maxLines: 2,
      ),
      _strField(
        data,
        'cta',
        'CTA final',
        fallback: 'Explore Dashboard →',
        mono: true,
      ),
    ]);
  }

  List<Widget> _buildKineticCubeFields(Map<String, dynamic> data) {
    return _spacedFields([
      Row(
        children: [
          Expanded(
            flex: 2,
            child: _strField(data, 'wordmark', 'Wordmark', fallback: 'FORGE'),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _strField(
              data,
              'monogram',
              'Monograma',
              fallback: 'F',
              mono: true,
            ),
          ),
        ],
      ),
      _strField(
        data,
        'subtitle',
        'Subtítulo',
        fallback: 'KINETIC\nSYSTEMS',
        maxLines: 2,
      ),
      _strField(
        data,
        'editorialCopy',
        'Texto editorial',
        fallback:
            'A MODULAR MOTION LANGUAGE BUILT FOR HIGH-CONTRAST 3D STORYTELLING.',
        maxLines: 3,
      ),
      _strListField(
        data,
        'chips',
        'Chips (1 por linha)',
        fallback: const ['3D', 'GRID', 'SPRING'],
        mono: true,
      ),
      _strField(data, 'cta', 'CTA final', fallback: 'MOTION FORGE', mono: true),
    ]);
  }

  List<Widget> _buildIsoEdgeFields(Map<String, dynamic> data) {
    return _spacedFields([
      _strField(
        data,
        'headline',
        'Headline',
        fallback: 'Build software that works at the edge',
        maxLines: 2,
      ),
      _strField(
        data,
        'highlightWord',
        'Palavra destacada',
        fallback: 'edge',
      ),
      _strField(
        data,
        'manifesto',
        'Manifesto',
        fallback:
            '75% of real-time data is created at the edge. Process it locally with zero cloud latency.',
        maxLines: 3,
      ),
      _strListField(
        data,
        'layers',
        'Camadas isométricas (1 por linha)',
        fallback: const [
          'Titanium Shell',
          'Edge Engine',
          'Sensor Array',
          'Local Vault',
        ],
        maxLines: 4,
      ),
      _strField(
        data,
        'command',
        'Comando do terminal',
        fallback: r'$ edge-node start --mesh',
        mono: true,
      ),
      _strField(
        data,
        'output',
        'Saída do terminal',
        fallback: '✓ 4 peers synced · 0.8ms p99',
        mono: true,
      ),
      Row(
        children: [
          Expanded(
            child: _strField(
              data,
              'closing',
              'Encerramento',
              fallback: 'Think Local-First.',
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _strField(
              data,
              'cta',
              'CTA final',
              fallback: 'Deploy Now →',
              mono: true,
            ),
          ),
        ],
      ),
    ]);
  }

  List<Widget> _buildHalftoneReelFields(Map<String, dynamic> data) {
    return _spacedFields([
      _strField(
        data,
        'openingLabel',
        'Abertura',
        fallback: '01 // SINGULARITY',
        mono: true,
      ),
      _strField(
        data,
        'chapter1',
        'Capítulo 1',
        fallback: '02 // SIGNAL FIELD',
        mono: true,
      ),
      _strField(
        data,
        'chapter2',
        'Capítulo 2',
        fallback: '03 // ORBITAL MESH',
        mono: true,
      ),
      _strField(
        data,
        'chapter3',
        'Capítulo 3',
        fallback: '04 // PROTOCOL',
        mono: true,
      ),
      _strField(
        data,
        'browserUrl',
        'URL do navegador',
        fallback: 'http://mesh.local/v1',
        mono: true,
      ),
      _strField(
        data,
        'closingLabel',
        'Encerramento',
        fallback: 'THE NEXT LAYER.',
        mono: true,
      ),
      _strField(data, 'cta', 'CTA final', fallback: 'MOTION FORGE', mono: true),
    ]);
  }

  List<Widget> _buildCustomFields(Map<String, dynamic> data) {
    final blocks = widget.scene.blocks;
    return [
      _LiveTextField(
        fieldKey: const Key('scene_field_tag'),
        label: 'Tag da cena',
        value: (data['tag'] as String?) ?? '',
        onChanged: (v) => _updateSceneData('tag', v),
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          const Text(
            'Blocos da timeline',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: MotionForgeColors.textSecondary,
            ),
          ),
          const Spacer(),
          Text(
            '${blocks.length} blocos',
            style: GoogleFonts.jetBrainsMono(
              fontSize: 11,
              color: MotionForgeColors.textMuted,
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      if (blocks.isEmpty)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: MotionForgeColors.bgBase,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: MotionForgeColors.border),
          ),
          child: const Text(
            'Nenhum bloco declarado em blocks[].',
            style: TextStyle(
              fontSize: 12,
              color: MotionForgeColors.textMuted,
            ),
          ),
        )
      else
        for (var i = 0; i < blocks.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: MotionForgeColors.bgBase,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: MotionForgeColors.border),
            ),
            child: Column(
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
                        color: MotionForgeColors.accentGlow,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        blocks[i].kind,
                        style: GoogleFonts.jetBrainsMono(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: MotionForgeColors.accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${blocks[i].start.toStringAsFixed(1)}s → ${blocks[i].end.toStringAsFixed(1)}s',
                      style: GoogleFonts.jetBrainsMono(
                        fontSize: 11,
                        color: MotionForgeColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                if (blocks[i].effect != null ||
                    blocks[i].transition != null ||
                    blocks[i].sfx != null) ...[
                  const SizedBox(height: 5),
                  Text(
                    [
                      if (blocks[i].effect != null) 'efeito: ${blocks[i].effect}',
                      if (blocks[i].transition != null)
                        'transição: ${blocks[i].transition}',
                      if (blocks[i].sfx != null) 'sfx: ${blocks[i].sfx}',
                    ].join(' · '),
                    style: const TextStyle(
                      fontSize: 11,
                      color: MotionForgeColors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
      const SizedBox(height: 10),
      FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: MotionForgeColors.accent,
          foregroundColor: MotionForgeColors.textPrimary,
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
        onPressed: widget.onAskAgentAdjust,
        icon: const Icon(Icons.auto_awesome_outlined, size: 16),
        label: const Text('Pedir edição ao Agente'),
      ),
    ];
  }

  Widget _buildVisualTab() {
    final config = widget.theme;
    final activePaletteId =
        ForgeFrameRenderer.resolvePalette(widget.scene, config).id;
    final activeFormat =
        ForgeFrameRenderer.resolveFormat(widget.scene, config).id;
    final stiffness =
        ((config.motion['springStiffness'] as num?)?.toDouble() ?? 260.0)
            .clamp(80.0, 500.0);
    final damping =
        ((config.motion['springDamping'] as num?)?.toDouble() ?? 24.0)
            .clamp(8.0, 50.0);
    final snapZoom = (config.motion['snapZoom'] as bool?) ?? true;
    final handheldNoise = (config.motion['handheldNoise'] as bool?) ?? false;

    final headingFontOptions = [
      ...ForgeThemeConfig.supportedHeadingFonts,
      if (!ForgeThemeConfig.supportedHeadingFonts.contains(config.headingFont))
        config.headingFont,
    ];
    final monoFontOptions = [
      ...ForgeThemeConfig.supportedMonoFonts,
      if (!ForgeThemeConfig.supportedMonoFonts.contains(config.monoFont))
        config.monoFont,
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _StatusHintRow(
            saving: widget.isSavingTheme,
            idleLabel: 'Ao vivo · motion-forge.theme.json',
            savingLabel: 'Salvando motion-forge.theme.json...',
          ),
          const SizedBox(height: 12),
          const Text(
            'Paleta Oficial',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: MotionForgeColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ForgeThemeConfig.presets.values.map((preset) {
              final selected = activePaletteId == preset.id;
              return _PaletteSwatchButton(
                key: Key('inspector_palette_${preset.id}'),
                preset: preset,
                selected: selected,
                onTap: () => widget.onThemeChanged(
                  config.applyPalettePreset(preset.id),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          const Text(
            'Formato do Vídeo',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: MotionForgeColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _FormatChip(
                  key: const Key('inspector_format_vertical'),
                  label: '9:16',
                  selected: activeFormat == 'vertical',
                  onTap: () => _updateFormat('vertical'),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _FormatChip(
                  key: const Key('inspector_format_square'),
                  label: '1:1',
                  selected: activeFormat == 'square',
                  onTap: () => _updateFormat('square'),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _FormatChip(
                  key: const Key('inspector_format_horizontal'),
                  label: '16:9',
                  selected: activeFormat == 'horizontal',
                  onTap: () => _updateFormat('horizontal'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          AdjustmentLabeledField(
            label: 'Fonte de Títulos',
            child: AdjustmentDarkDropdown<String>(
              value: config.headingFont,
              items: headingFontOptions
                  .map(
                    (f) => DropdownMenuItem<String>(value: f, child: Text(f)),
                  )
                  .toList(),
              onChanged: (next) {
                if (next == null) return;
                widget.onThemeChanged(config.copyWith(headingFont: next));
              },
            ),
          ),
          const SizedBox(height: 10),
          AdjustmentLabeledField(
            label: 'Fonte Monoespaçada',
            child: AdjustmentDarkDropdown<String>(
              value: config.monoFont,
              items: monoFontOptions
                  .map(
                    (f) => DropdownMenuItem<String>(value: f, child: Text(f)),
                  )
                  .toList(),
              onChanged: (next) {
                if (next == null) return;
                widget.onThemeChanged(config.copyWith(monoFont: next));
              },
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Texturas & Grade',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: MotionForgeColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: MotionForgeColors.bgBase,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: MotionForgeColors.border),
            ),
            child: Column(
              children: [
                for (var i = 0; i < _textureLabels.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  AdjustmentSwitchRow(
                    label: _textureLabels[i].$2,
                    value: config.textures[_textureLabels[i].$1] ?? false,
                    onChanged: (v) => _updateTexture(_textureLabels[i].$1, v),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Física de Mola (Motion)',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: MotionForgeColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          AdjustmentSliderRow(
            label: 'Rigidez (springStiffness)',
            valueText: stiffness.round().toString(),
            value: stiffness,
            min: 80,
            max: 500,
            divisions: 42,
            onChanged: (v) => _updateMotion('springStiffness', v.round()),
          ),
          AdjustmentSliderRow(
            label: 'Amortecimento (springDamping)',
            valueText: damping.round().toString(),
            value: damping,
            min: 8,
            max: 50,
            divisions: 42,
            onChanged: (v) => _updateMotion('springDamping', v.round()),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: MotionForgeColors.bgBase,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: MotionForgeColors.border),
            ),
            child: Column(
              children: [
                AdjustmentSwitchRow(
                  label: 'Snap Zoom',
                  value: snapZoom,
                  onChanged: (v) => _updateMotion('snapZoom', v),
                ),
                const Divider(height: 1),
                AdjustmentSwitchRow(
                  label: 'Ruído de câmera (handheldNoise)',
                  value: handheldNoise,
                  onChanged: (v) => _updateMotion('handheldNoise', v),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSoundTab() {
    final sound = widget.sound;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _StatusHintRow(
            saving: widget.isSavingSound,
            idleLabel: 'Ao vivo · motion-forge.sound.json',
            savingLabel: 'Salvando motion-forge.sound.json...',
          ),
          const SizedBox(height: 12),
          const Text(
            'Master & Voz',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: MotionForgeColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          AdjustmentSliderRow(
            label: 'Volume Master',
            valueText: '${(sound.masterVolume * 100).round()}%',
            value: sound.masterVolume.clamp(0.0, 1.0),
            min: 0.0,
            max: 1.0,
            divisions: 20,
            onChanged: (v) =>
                widget.onSoundChanged(sound.copyWith(masterVolume: v)),
          ),
          AdjustmentSliderRow(
            label: 'Volume da Locução',
            valueText: _formatDb(sound.voiceVolumeDb),
            value: sound.voiceVolumeDb.clamp(-12.0, 12.0),
            min: -12.0,
            max: 12.0,
            divisions: 48,
            onChanged: (v) =>
                widget.onSoundChanged(sound.copyWith(voiceVolumeDb: v)),
          ),
          const SizedBox(height: 12),
          const Text(
            'Trilha & Ducking',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: MotionForgeColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          _LiveTextField(
            fieldKey: const Key('sound_field_musicTrack'),
            label: 'Arquivo da Trilha',
            value: sound.musicTrack,
            mono: true,
            onChanged: (v) => widget.onSoundChanged(
              sound.copyWith(
                musicTrack: v.trim().isEmpty ? sound.musicTrack : v.trim(),
              ),
            ),
          ),
          const SizedBox(height: 8),
          AdjustmentSliderRow(
            label: 'Ganho da Música',
            valueText: _formatDb(sound.musicGainDb),
            value: sound.musicGainDb.clamp(-30.0, 0.0),
            min: -30.0,
            max: 0.0,
            divisions: 60,
            onChanged: (v) =>
                widget.onSoundChanged(sound.copyWith(musicGainDb: v)),
          ),
          AdjustmentSliderRow(
            label: 'Ducking na fala',
            valueText: _formatDb(sound.duckingDb),
            value: sound.duckingDb.clamp(-24.0, 0.0),
            min: -24.0,
            max: 0.0,
            divisions: 48,
            onChanged: (v) =>
                widget.onSoundChanged(sound.copyWith(duckingDb: v)),
          ),
          AdjustmentSliderRow(
            label: 'Fade In',
            valueText: '${sound.fadeInSec.toStringAsFixed(2)} s',
            value: sound.fadeInSec.clamp(0.0, 3.0),
            min: 0.0,
            max: 3.0,
            divisions: 30,
            onChanged: (v) =>
                widget.onSoundChanged(sound.copyWith(fadeInSec: v)),
          ),
          AdjustmentSliderRow(
            label: 'Fade Out',
            valueText: '${sound.fadeOutSec.toStringAsFixed(2)} s',
            value: sound.fadeOutSec.clamp(0.0, 3.0),
            min: 0.0,
            max: 3.0,
            divisions: 30,
            onChanged: (v) =>
                widget.onSoundChanged(sound.copyWith(fadeOutSec: v)),
          ),
          const SizedBox(height: 12),
          const Text(
            'Loudness',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: MotionForgeColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          AdjustmentSliderRow(
            label: 'Alvo Integrado',
            valueText: '${sound.targetLufs.toStringAsFixed(1)} LUFS',
            value: sound.targetLufs.clamp(-24.0, -6.0),
            min: -24.0,
            max: -6.0,
            divisions: 36,
            onChanged: (v) =>
                widget.onSoundChanged(sound.copyWith(targetLufs: v)),
          ),
          AdjustmentSliderRow(
            label: 'True Peak Máximo',
            valueText: _formatDb(sound.truePeakDb, unit: 'dBTP'),
            value: sound.truePeakDb.clamp(-6.0, 0.0),
            min: -6.0,
            max: 0.0,
            divisions: 24,
            onChanged: (v) =>
                widget.onSoundChanged(sound.copyWith(truePeakDb: v)),
          ),
          const SizedBox(height: 12),
          const Text(
            'SFX Mecânicos',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: MotionForgeColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: MotionForgeColors.bgBase,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: MotionForgeColors.border),
            ),
            child: Column(
              children: [
                AdjustmentSwitchRow(
                  label: 'Ativar SFX mecânicos',
                  value: sound.sfxEnabled,
                  onChanged: (v) =>
                      widget.onSoundChanged(sound.copyWith(sfxEnabled: v)),
                ),
                for (final toggle in _sfxToggleLabels) ...[
                  const Divider(height: 1),
                  AdjustmentSwitchRow(
                    label: toggle.$2,
                    value: sound.sfxToggles[toggle.$1] ?? false,
                    onChanged: sound.sfxEnabled
                        ? (v) => _updateSfxToggle(toggle.$1, v)
                        : null,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          AdjustmentSliderRow(
            label: 'Volume dos SFX',
            valueText: _formatDb(sound.sfxVolumeDb),
            value: sound.sfxVolumeDb.clamp(-24.0, 6.0),
            min: -24.0,
            max: 6.0,
            divisions: 60,
            onChanged: (v) =>
                widget.onSoundChanged(sound.copyWith(sfxVolumeDb: v)),
          ),
        ],
      ),
    );
  }

  static String _formatDb(double value, {String unit = 'dB'}) {
    final sign = value > 0 ? '+' : '';
    return '$sign${value.toStringAsFixed(1)} $unit';
  }
}

class _MicroTabButton extends StatelessWidget {
  const _MicroTabButton({
    super.key,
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
      borderRadius: BorderRadius.circular(7),
      onTap: onTap,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: selected
              ? MotionForgeColors.accentGlow
              : MotionForgeColors.bgSurface,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: selected
                ? MotionForgeColors.accent
                : MotionForgeColors.border,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: selected
                  ? MotionForgeColors.accent
                  : MotionForgeColors.textSecondary,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected
                      ? MotionForgeColors.textPrimary
                      : MotionForgeColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusHintRow extends StatelessWidget {
  const _StatusHintRow({
    required this.saving,
    required this.idleLabel,
    required this.savingLabel,
  });

  final bool saving;
  final String idleLabel;
  final String savingLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: saving
                ? MotionForgeColors.warning
                : MotionForgeColors.success,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            saving ? savingLabel : idleLabel,
            style: GoogleFonts.jetBrainsMono(
              fontSize: 10.5,
              color: MotionForgeColors.textMuted,
            ),
          ),
        ),
      ],
    );
  }
}

class _LiveTextField extends StatefulWidget {
  const _LiveTextField({
    required this.label,
    required this.value,
    required this.onChanged,
    this.fieldKey,
    this.mono = false,
    this.maxLines = 1,
    this.keyboardType,
  });

  final Key? fieldKey;
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final bool mono;
  final int maxLines;
  final TextInputType? keyboardType;

  @override
  State<_LiveTextField> createState() => _LiveTextFieldState();
}

class _LiveTextFieldState extends State<_LiveTextField> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
    _focusNode = FocusNode();
  }

  @override
  void didUpdateWidget(covariant _LiveTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focusNode.hasFocus && _controller.text != widget.value) {
      _controller.text = widget.value;
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AdjustmentLabeledField(
      label: widget.label,
      child: TextField(
        key: widget.fieldKey,
        controller: _controller,
        focusNode: _focusNode,
        maxLines: widget.maxLines,
        keyboardType: widget.keyboardType,
        onChanged: widget.onChanged,
        style: widget.mono
            ? GoogleFonts.jetBrainsMono(
                fontSize: 12,
                color: MotionForgeColors.textPrimary,
              )
            : const TextStyle(
                fontSize: 12.5,
                color: MotionForgeColors.textPrimary,
              ),
      ),
    );
  }
}

class _FormatChip extends StatelessWidget {
  const _FormatChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(7),
      onTap: onTap,
      child: Container(
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? MotionForgeColors.accentGlow
              : MotionForgeColors.bgBase,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: selected
                ? MotionForgeColors.accent
                : MotionForgeColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected
                ? MotionForgeColors.textPrimary
                : MotionForgeColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _PaletteSwatchButton extends StatelessWidget {
  const _PaletteSwatchButton({
    super.key,
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  final ForgePalettePreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = parseHexColor(preset.background, MotionForgeColors.bgBase);
    final fg = parseHexColor(preset.foreground, MotionForgeColors.textPrimary);
    final accent = parseHexColor(preset.accent, MotionForgeColors.accent);
    final error = parseHexColor(preset.error, MotionForgeColors.danger);

    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? MotionForgeColors.accentGlow
              : MotionForgeColors.bgBase,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: selected
                ? MotionForgeColors.accent
                : MotionForgeColors.borderStrong,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final c in [bg, fg, accent, error]) ...[
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white24, width: 0.7),
                ),
              ),
              const SizedBox(width: 2.5),
            ],
            const SizedBox(width: 4),
            Text(
              preset.label,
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
