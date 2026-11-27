import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../models/delivery_context.dart';
import '../../../models/project_session.dart';
import '../../../providers/sessions_provider.dart';
import '../../../services/skill_config_parser.dart';
import '../../../theme/motion_forge_theme.dart';
import 'adjustment_widgets.dart';

/// Visual & Theme (`motion-forge.theme.json`) section inside the Studio Adjustments tab.
class VisualAdjustmentsSection extends ConsumerStatefulWidget {
  const VisualAdjustmentsSection({
    super.key,
    required this.session,
    this.delivery,
  });

  final ProjectSession session;
  final DeliveryContext? delivery;

  @override
  ConsumerState<VisualAdjustmentsSection> createState() =>
      _VisualAdjustmentsSectionState();
}

class _VisualAdjustmentsSectionState
    extends ConsumerState<VisualAdjustmentsSection> {
  static const List<(String, String)> _templateOptions = [
    ('benchmark', 'Benchmark'),
    ('commit', 'Commit'),
    ('bug-hunt', 'Bug Hunt'),
    ('stack-compare', 'Stack Compare'),
    ('deploy', 'Deploy'),
  ];

  static const List<(String, String)> _textureLabels = [
    ('dotGrid', 'Grade pontilhada (dotGrid)'),
    ('scanlines', 'Linhas de varredura (scanlines)'),
    ('filmNoise', 'Granulação de filme (filmNoise)'),
    ('crtVignette', 'Vinheta CRT (crtVignette)'),
    ('gridPulse', 'Pulso da grade (gridPulse)'),
  ];

  String? _loadedThemePath;
  ForgeThemeConfig? _themeConfig;
  bool _savingTheme = false;
  bool _creatingTheme = false;

  final TextEditingController _bgHexController = TextEditingController();
  final TextEditingController _fgHexController = TextEditingController();
  final TextEditingController _accentHexController = TextEditingController();
  final TextEditingController _errorHexController = TextEditingController();

  String? get _resolvedThemePath =>
      widget.delivery?.themeConfigPath ?? widget.session.themeConfigPath;

  @override
  void initState() {
    super.initState();
    unawaited(_loadThemeIfNeeded(_resolvedThemePath));
  }

  @override
  void didUpdateWidget(covariant VisualAdjustmentsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldPath =
        oldWidget.delivery?.themeConfigPath ?? oldWidget.session.themeConfigPath;
    final nextPath = _resolvedThemePath;
    if (nextPath != oldPath) {
      unawaited(_loadThemeIfNeeded(nextPath));
    }
  }

  @override
  void dispose() {
    _bgHexController.dispose();
    _fgHexController.dispose();
    _accentHexController.dispose();
    _errorHexController.dispose();
    super.dispose();
  }

  void _syncColorControllers(ForgeThemeConfig config) {
    _bgHexController.text = config.background;
    _fgHexController.text = config.foreground;
    _accentHexController.text = config.accent;
    _errorHexController.text = config.error;
  }

  Future<void> _loadThemeIfNeeded(String? path) async {
    if (path == null) {
      if (mounted) {
        setState(() {
          _loadedThemePath = null;
          _themeConfig = null;
        });
      }
      return;
    }
    if (path == _loadedThemePath && _themeConfig != null) return;

    try {
      final content = await File(path).readAsString();
      final parsed = SkillConfigParser.parseThemeJson(content);
      if (!mounted) return;
      setState(() {
        _loadedThemePath = path;
        _themeConfig = parsed;
        _syncColorControllers(parsed);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadedThemePath = path;
        _themeConfig = null;
      });
    }
  }

  Future<void> _createDefaultTheme() async {
    if (_creatingTheme) return;
    final targetDir =
        widget.delivery?.directoryPath ?? widget.session.projectPath;
    final themePath = p.join(targetDir, 'motion-forge.theme.json');

    setState(() => _creatingTheme = true);
    try {
      final file = File(themePath);
      await file.parent.create(recursive: true);
      await file.writeAsString(SkillConfigParser.defaultThemeJson());
      await ref.read(sessionsProvider.notifier).refreshProject(widget.session.id);
      await _loadThemeIfNeeded(themePath);
      if (!mounted) return;
      setState(() => _creatingTheme = false);
      showAdjustmentSnack(context, 'Configuração visual criada com sucesso.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _creatingTheme = false);
      showAdjustmentSnack(context, 'Erro ao criar configuração visual: $e');
    }
  }

  Future<void> _saveTheme() async {
    final path = _resolvedThemePath ?? _loadedThemePath;
    final current = _themeConfig;
    if (path == null || current == null) return;

    final updated = current.copyWith(
      background: _nonEmptyOr(_bgHexController.text, current.background),
      foreground: _nonEmptyOr(_fgHexController.text, current.foreground),
      accent: _nonEmptyOr(_accentHexController.text, current.accent),
      error: _nonEmptyOr(_errorHexController.text, current.error),
    );

    setState(() => _savingTheme = true);
    try {
      final file = File(path);
      final nextContent = SkillConfigParser.serializeThemeJson(updated);
      await file.writeAsString(nextContent);
      await ref.read(sessionsProvider.notifier).refreshProject(widget.session.id);
      if (!mounted) return;
      setState(() {
        _themeConfig = updated;
        _syncColorControllers(updated);
        _savingTheme = false;
      });
      showAdjustmentSnack(context, 'Ajustes visuais salvos com sucesso.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _savingTheme = false);
      showAdjustmentSnack(context, 'Erro ao salvar ajustes visuais: $e');
    }
  }

  static String _nonEmptyOr(String raw, String fallback) {
    final trimmed = raw.trim();
    return trimmed.isEmpty ? fallback : trimmed;
  }

  void _updateFormat(ForgeThemeConfig config, String nextFormat) {
    final nextPreview = Map<String, dynamic>.from(config.preview);
    switch (nextFormat) {
      case 'vertical':
        nextPreview['width'] = 720;
        nextPreview['height'] = 1280;
      case 'horizontal':
        nextPreview['width'] = 1280;
        nextPreview['height'] = 720;
      case 'square':
        nextPreview['width'] = 720;
        nextPreview['height'] = 720;
    }
    setState(() {
      _themeConfig = config.copyWith(
        format: nextFormat,
        preview: Map<String, dynamic>.unmodifiable(nextPreview),
      );
    });
  }

  void _updateMotion(ForgeThemeConfig config, String key, dynamic value) {
    final nextMotion = Map<String, dynamic>.from(config.motion);
    nextMotion[key] = value;
    setState(() {
      _themeConfig = config.copyWith(
        motion: Map<String, dynamic>.unmodifiable(nextMotion),
      );
    });
  }

  void _updateTexture(ForgeThemeConfig config, String key, bool value) {
    final nextTextures = Map<String, bool>.from(config.textures);
    nextTextures[key] = value;
    setState(() {
      _themeConfig = config.copyWith(
        textures: Map<String, bool>.unmodifiable(nextTextures),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final themePath = _resolvedThemePath;
    final config = _themeConfig;

    if ((themePath == null && _loadedThemePath == null) || config == null) {
      return MissingConfigState(
        icon: Icons.palette_outlined,
        title: themePath == null
            ? 'Visual ainda não configurado'
            : 'Não foi possível ler as configurações visuais',
        subtitle: themePath == null
            ? 'Crie o arquivo motion-forge.theme.json agora ou aguarde o assistente gerar o projeto para ajustar paleta, modelo, fontes e física.'
            : 'Verifique se o arquivo motion-forge.theme.json está válido e recarregue para continuar.',
        primaryLabel: themePath == null
            ? (_creatingTheme ? 'Criando...' : 'Criar Configuração Visual')
            : null,
        primaryIcon: Icons.add_circle_outline,
        onPrimaryAction:
            themePath == null && !_creatingTheme ? _createDefaultTheme : null,
        onReload: () =>
            ref.read(sessionsProvider.notifier).refreshProject(widget.session.id),
      );
    }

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
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.palette_outlined,
                size: 16,
                color: MotionForgeColors.accent,
              ),
              const SizedBox(width: 6),
              const Text(
                'Identidade & Formato',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              _FormatSelector(
                format: config.format,
                onChanged: (next) => _updateFormat(config, next),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Paleta Oficial',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: MotionForgeColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ForgeThemeConfig.presets.values.map((preset) {
              final selected = config.palette == preset.id;
              return _PalettePresetCard(
                preset: preset,
                selected: selected,
                onTap: () {
                  final next = config.applyPalettePreset(preset.id);
                  setState(() {
                    _themeConfig = next;
                    _syncColorControllers(next);
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _HexColorField(
                label: 'Fundo',
                controller: _bgHexController,
                onChanged: () => setState(() {}),
              ),
              _HexColorField(
                label: 'Texto',
                controller: _fgHexController,
                onChanged: () => setState(() {}),
              ),
              _HexColorField(
                label: 'Destaque',
                controller: _accentHexController,
                onChanged: () => setState(() {}),
              ),
              _HexColorField(
                label: 'Erro',
                controller: _errorHexController,
                onChanged: () => setState(() {}),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Modelo de Cena',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: MotionForgeColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ..._templateOptions.map((entry) {
                final selected = config.template == entry.$1;
                return ChoiceChip(
                  label: Text(entry.$2),
                  selected: selected,
                  selectedColor: MotionForgeColors.accentGlow,
                  backgroundColor: MotionForgeColors.bgSurface,
                  side: BorderSide(
                    color: selected
                        ? MotionForgeColors.accent
                        : MotionForgeColors.border,
                  ),
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected
                        ? MotionForgeColors.textPrimary
                        : MotionForgeColors.textSecondary,
                  ),
                  onSelected: (_) => setState(
                    () => _themeConfig = config.copyWith(template: entry.$1),
                  ),
                );
              }),
              if (config.template == 'custom')
                ChoiceChip(
                  label: const Text('Personalizado'),
                  selected: true,
                  selectedColor: MotionForgeColors.accentGlow,
                  backgroundColor: MotionForgeColors.bgSurface,
                  side: const BorderSide(color: MotionForgeColors.accent),
                  labelStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: MotionForgeColors.textPrimary,
                  ),
                  onSelected: (_) {},
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: AdjustmentLabeledField(
                  label: 'Fonte de Títulos',
                  child: AdjustmentDarkDropdown<String>(
                    value: config.headingFont,
                    items: headingFontOptions
                        .map(
                          (f) => DropdownMenuItem<String>(
                            value: f,
                            child: Text(f),
                          ),
                        )
                        .toList(),
                    onChanged: (next) {
                      if (next == null) return;
                      setState(
                        () => _themeConfig = config.copyWith(headingFont: next),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AdjustmentLabeledField(
                  label: 'Fonte Monoespaçada',
                  child: AdjustmentDarkDropdown<String>(
                    value: config.monoFont,
                    items: monoFontOptions
                        .map(
                          (f) => DropdownMenuItem<String>(
                            value: f,
                            child: Text(f),
                          ),
                        )
                        .toList(),
                    onChanged: (next) {
                      if (next == null) return;
                      setState(
                        () => _themeConfig = config.copyWith(monoFont: next),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Texturas & Grade',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: MotionForgeColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: MotionForgeColors.bgSurface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: MotionForgeColors.border),
            ),
            child: Column(
              children: [
                for (var i = 0; i < _textureLabels.length; i++) ...[
                  if (i > 0) const Divider(),
                  AdjustmentSwitchRow(
                    label: _textureLabels[i].$2,
                    value: config.textures[_textureLabels[i].$1] ?? false,
                    onChanged: (v) =>
                        _updateTexture(config, _textureLabels[i].$1, v),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Física de Mola (Motion)',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: MotionForgeColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          AdjustmentSliderRow(
            label: 'Rigidez da mola (springStiffness)',
            valueText: stiffness.round().toString(),
            value: stiffness,
            min: 80,
            max: 500,
            divisions: 42,
            onChanged: (v) =>
                _updateMotion(config, 'springStiffness', v.round()),
          ),
          AdjustmentSliderRow(
            label: 'Amortecimento (springDamping)',
            valueText: damping.round().toString(),
            value: damping,
            min: 8,
            max: 50,
            divisions: 42,
            onChanged: (v) => _updateMotion(config, 'springDamping', v.round()),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: MotionForgeColors.bgSurface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: MotionForgeColors.border),
            ),
            child: Column(
              children: [
                AdjustmentSwitchRow(
                  label: 'Snap Zoom',
                  value: snapZoom,
                  onChanged: (v) => _updateMotion(config, 'snapZoom', v),
                ),
                const Divider(),
                AdjustmentSwitchRow(
                  label: 'Ruído de câmera (handheldNoise)',
                  value: handheldNoise,
                  onChanged: (v) => _updateMotion(config, 'handheldNoise', v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: MotionForgeColors.accent,
              foregroundColor: MotionForgeColors.textPrimary,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _savingTheme ? null : _saveTheme,
            icon: const Icon(Icons.save_outlined, size: 18),
            label: Text(
              _savingTheme ? 'Salvando...' : 'Salvar Ajustes Visuais',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _FormatSelector extends StatelessWidget {
  const _FormatSelector({required this.format, required this.onChanged});

  final String format;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final normalized = format.toLowerCase();
    return Container(
      decoration: BoxDecoration(
        color: MotionForgeColors.bgSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: MotionForgeColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _FormatChip(
            label: '9:16',
            selected: normalized == 'vertical',
            onTap: () => onChanged('vertical'),
          ),
          _FormatChip(
            label: '16:9',
            selected: normalized == 'horizontal',
            onTap: () => onChanged('horizontal'),
          ),
          _FormatChip(
            label: '1:1',
            selected: normalized == 'square',
            onTap: () => onChanged('square'),
          ),
        ],
      ),
    );
  }
}

class _FormatChip extends StatelessWidget {
  const _FormatChip({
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? MotionForgeColors.accentGlow : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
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

class _PalettePresetCard extends StatelessWidget {
  const _PalettePresetCard({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  final ForgePalettePreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final swatches = [
      _parseHex(preset.background),
      _parseHex(preset.foreground),
      _parseHex(preset.accent),
      _parseHex(preset.error),
    ];

    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? MotionForgeColors.accentGlow
              : MotionForgeColors.bgSurface,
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
            for (final color in swatches) ...[
              Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white24,
                    width: 0.75,
                  ),
                ),
              ),
              const SizedBox(width: 3),
            ],
            const SizedBox(width: 5),
            Text(
              preset.label,
              style: TextStyle(
                fontSize: 12,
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

  static Color _parseHex(String raw) {
    final hex = raw.trim().replaceFirst('#', '');
    final parsed = int.tryParse(hex, radix: 16);
    if (parsed == null || hex.length != 6) {
      return MotionForgeColors.bgElevated;
    }
    return Color(0xFF000000 | parsed);
  }
}

class _HexColorField extends StatelessWidget {
  const _HexColorField({
    required this.label,
    required this.controller,
    required this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final swatch = _parseHexColor(controller.text);
    return SizedBox(
      width: 148,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: MotionForgeColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: controller,
            onChanged: (_) => onChanged(),
            style: const TextStyle(fontSize: 12.5),
            decoration: InputDecoration(
              hintText: '#0A0F0A',
              prefixIcon: Padding(
                padding: const EdgeInsets.all(9),
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: swatch ?? MotionForgeColors.bgElevated,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: MotionForgeColors.borderStrong,
                    ),
                  ),
                ),
              ),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 34,
                minHeight: 34,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Color? _parseHexColor(String raw) {
    var hex = raw.trim().replaceFirst('#', '');
    if (hex.length == 3) {
      hex = hex.split('').map((c) => '$c$c').join();
    }
    if (hex.length != 6) return null;
    final parsed = int.tryParse(hex, radix: 16);
    if (parsed == null) return null;
    return Color(0xFF000000 | parsed);
  }
}
