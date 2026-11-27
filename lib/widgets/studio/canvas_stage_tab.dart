import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path/path.dart' as p;

import '../../engine/forge_engine.dart';
import '../../models/project_session.dart';
import '../../providers/sessions_provider.dart';
import '../../services/ffmpeg_installer_service.dart';
import '../../services/forge_video_exporter.dart';
import '../../services/skill_config_parser.dart';
import '../../theme/motion_forge_theme.dart';
import 'canvas/scene_inspector_panel.dart';
import 'canvas/template_gallery_view.dart';

/// Native Flutter Canvas Stage tab: Template Gallery when no `scene.json`
/// exists yet, and Live Studio (60fps Viewport + Side Inspector + Live-Reload)
/// when a scene is active.
class CanvasStageTab extends ConsumerStatefulWidget {
  const CanvasStageTab({
    super.key,
    required this.session,
    this.exporter = const ForgeVideoExporter(),
    this.ffmpegInstaller,
    this.ffmpegPathResolver,
  });

  final ProjectSession session;
  final ForgeVideoExporter exporter;
  final FfmpegInstallerService? ffmpegInstaller;
  final Future<String?> Function()? ffmpegPathResolver;

  @override
  ConsumerState<CanvasStageTab> createState() => _CanvasStageTabState();
}

class _CanvasStageTabState extends ConsumerState<CanvasStageTab>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration? _lastTickElapsed;

  ForgeSceneDocument _scene = ForgeSceneDocument.forTemplate('benchmark');
  ForgeThemeConfig _theme = const ForgeThemeConfig();
  ForgeSoundConfig _sound = const ForgeSoundConfig();
  ForgeRenderMode _renderMode = ForgeRenderMode.draft;

  double _timeSec = 0.0;
  bool _isPlaying = false;
  bool _loop = true;

  bool _showTemplateGallery = true;
  bool _hasSceneFile = false;
  bool _inspectorExpanded = true;
  String _selectedGalleryFormat = 'vertical';

  bool _isSavingScene = false;
  bool _isSavingTheme = false;
  bool _isSavingSound = false;
  int _localEditGeneration = 0;
  Timer? _sceneSaveTimer;
  Timer? _themeSaveTimer;
  Timer? _soundSaveTimer;

  bool _isExportingMp4 = false;
  bool _isExportingPng = false;
  bool _isExportingWav = false;
  ForgeExportProgress? _exportProgress;
  ForgeExportCancellationToken? _cancelToken;

  bool _checkingFfmpeg = true;
  String? _ffmpegPath;
  bool _installingFfmpeg = false;
  String _installStage = '';
  double? _installProgress;

  bool _hasVoiceAudio = false;
  bool _hasMusicAudio = false;

  String? _loadError;
  String? _loadedDeliveryId;
  String? _loadedScenePath;
  String? _loadedThemePath;
  String? _loadedSoundPath;
  DateTime? _loadedSceneMtime;
  DateTime? _loadedThemeMtime;
  DateTime? _loadedSoundMtime;

  StreamSubscription<FileSystemEvent>? _dirWatchSub;
  Timer? _dirWatchDebounce;
  String? _watchedDirPath;

  String get _activeDir =>
      widget.session.activeDelivery?.directoryPath ??
      widget.session.projectPath;

  String get _activeDeliveryLabel =>
      widget.session.activeDelivery?.label ?? widget.session.name;

  String get _targetSceneFilePath =>
      widget.session.sceneConfigPath ??
      p.join(_activeDir, 'motion-forge.scene.json');

  String get _targetThemeFilePath =>
      widget.session.themeConfigPath ??
      p.join(_activeDir, 'motion-forge.theme.json');

  String get _targetSoundFilePath =>
      widget.session.soundConfigPath ??
      p.join(_activeDir, 'motion-forge.sound.json');

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    unawaited(_loadConfigs(force: true));
    unawaited(_checkFfmpeg());
    _restartDirectoryWatcher();
  }

  @override
  void didUpdateWidget(covariant CanvasStageTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldDeliveryId = oldWidget.session.activeDelivery?.id;
    final nextDeliveryId = widget.session.activeDelivery?.id;

    final pathsChanged =
        oldDeliveryId != nextDeliveryId ||
        oldWidget.session.projectPath != widget.session.projectPath ||
        oldWidget.session.sceneConfigPath != widget.session.sceneConfigPath ||
        oldWidget.session.themeConfigPath != widget.session.themeConfigPath ||
        oldWidget.session.soundConfigPath != widget.session.soundConfigPath;

    if (pathsChanged) {
      _cancelPendingSaves();
      unawaited(_loadConfigs(force: true));
      _restartDirectoryWatcher();
    } else if (widget.session != oldWidget.session) {
      unawaited(_reloadIfFilesModified());
      _refreshDetectedAudio();
    }
  }

  @override
  void dispose() {
    _cancelPendingSaves();
    _dirWatchDebounce?.cancel();
    unawaited(_dirWatchSub?.cancel());
    _cancelToken?.cancel();
    _ticker.dispose();
    super.dispose();
  }

  void _cancelPendingSaves() {
    _sceneSaveTimer?.cancel();
    _sceneSaveTimer = null;
    _themeSaveTimer?.cancel();
    _themeSaveTimer = null;
    _soundSaveTimer?.cancel();
    _soundSaveTimer = null;
  }

  void _restartDirectoryWatcher() {
    final targetDir = _activeDir;
    if (_watchedDirPath == targetDir && _dirWatchSub != null) return;

    _dirWatchDebounce?.cancel();
    unawaited(_dirWatchSub?.cancel());
    _dirWatchSub = null;
    _watchedDirPath = targetDir;

    final dir = Directory(targetDir);
    if (!dir.existsSync()) return;

    try {
      _dirWatchSub = dir.watch(recursive: true).listen(
        (event) {
          if (!_isRelevantWatchEvent(event.path)) return;
          _dirWatchDebounce?.cancel();
          _dirWatchDebounce = Timer(const Duration(milliseconds: 200), () {
            if (!mounted) return;
            unawaited(_reloadIfFilesModified());
            _refreshDetectedAudio();
          });
        },
        onError: (_) {},
      );
    } catch (_) {
      // Directory watching is best-effort.
    }
  }

  bool _isRelevantWatchEvent(String eventPath) {
    final base = p.basename(eventPath).toLowerCase();
    if (base == 'motion-forge.scene.json' ||
        base == 'motion-forge.theme.json' ||
        base == 'motion-forge.sound.json') {
      return true;
    }
    final normalized = eventPath.replaceAll('\\', '/').toLowerCase();
    if (normalized.contains('/assets/audio/')) {
      return base.endsWith('.mp3') ||
          base.endsWith('.wav') ||
          base.endsWith('.m4a');
    }
    return false;
  }

  Future<void> _reloadIfFilesModified() async {
    if (_isSavingScene ||
        _isSavingTheme ||
        _isSavingSound ||
        _sceneSaveTimer != null ||
        _themeSaveTimer != null ||
        _soundSaveTimer != null) {
      return;
    }

    final scenePath = _resolvedExistingScenePath();
    final themePath = _resolvedExistingThemePath();
    final soundPath = _resolvedExistingSoundPath();

    final sceneMtime = await _readMtime(scenePath);
    final themeMtime = await _readMtime(themePath);
    final soundMtime = await _readMtime(soundPath);

    if (sceneMtime != _loadedSceneMtime ||
        themeMtime != _loadedThemeMtime ||
        soundMtime != _loadedSoundMtime ||
        scenePath != _loadedScenePath) {
      await _loadConfigs(force: true);
    }
  }

  String? _resolvedExistingScenePath() {
    if (widget.session.sceneConfigPath != null &&
        File(widget.session.sceneConfigPath!).existsSync()) {
      return widget.session.sceneConfigPath;
    }
    final candidate = p.join(_activeDir, 'motion-forge.scene.json');
    return File(candidate).existsSync() ? candidate : null;
  }

  String? _resolvedExistingThemePath() {
    if (widget.session.themeConfigPath != null &&
        File(widget.session.themeConfigPath!).existsSync()) {
      return widget.session.themeConfigPath;
    }
    final candidate = p.join(_activeDir, 'motion-forge.theme.json');
    return File(candidate).existsSync() ? candidate : null;
  }

  String? _resolvedExistingSoundPath() {
    if (widget.session.soundConfigPath != null &&
        File(widget.session.soundConfigPath!).existsSync()) {
      return widget.session.soundConfigPath;
    }
    final candidate = p.join(_activeDir, 'motion-forge.sound.json');
    return File(candidate).existsSync() ? candidate : null;
  }

  Future<DateTime?> _readMtime(String? path) async {
    if (path == null) return null;
    try {
      final file = File(path);
      if (!await file.exists()) return null;
      return await file.lastModified();
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadConfigs({bool force = false}) async {
    final startGeneration = _localEditGeneration;
    final deliveryId = widget.session.activeDelivery?.id;
    final scenePath = _resolvedExistingScenePath();
    final themePath = _resolvedExistingThemePath();
    final soundPath = _resolvedExistingSoundPath();

    if (!force &&
        deliveryId == _loadedDeliveryId &&
        scenePath == _loadedScenePath &&
        themePath == _loadedThemePath &&
        soundPath == _loadedSoundPath) {
      return;
    }

    var nextTheme = const ForgeThemeConfig();
    DateTime? nextThemeMtime;
    var nextSound = const ForgeSoundConfig();
    DateTime? nextSoundMtime;
    ForgeSceneDocument nextScene = ForgeSceneDocument.forTemplate(
      nextTheme.template,
    ).copyWith(palette: nextTheme.palette, format: nextTheme.format);
    DateTime? nextSceneMtime;
    String? errorMsg;
    var hasSceneFile = false;

    String? themeRaw;
    String? soundRaw;
    String? sceneRaw;

    await Future.wait([
      if (themePath != null)
        () async {
          try {
            final file = File(themePath);
            if (await file.exists()) {
              nextThemeMtime = await file.lastModified();
              themeRaw = await file.readAsString();
            }
          } catch (_) {}
        }(),
      if (soundPath != null)
        () async {
          try {
            final file = File(soundPath);
            if (await file.exists()) {
              nextSoundMtime = await file.lastModified();
              soundRaw = await file.readAsString();
            }
          } catch (_) {}
        }(),
      if (scenePath != null)
        () async {
          try {
            final file = File(scenePath);
            if (await file.exists()) {
              hasSceneFile = true;
              nextSceneMtime = await file.lastModified();
              sceneRaw = await file.readAsString();
            }
          } catch (e) {
            hasSceneFile = true;
            errorMsg = 'Erro ao ler motion-forge.scene.json: $e';
          }
        }(),
    ]);

    if (themeRaw != null) {
      try {
        nextTheme = SkillConfigParser.parseThemeJson(themeRaw!);
      } catch (_) {}
    }
    if (soundRaw != null) {
      try {
        nextSound = SkillConfigParser.parseSoundJson(soundRaw!);
      } catch (_) {}
    }
    if (sceneRaw != null) {
      try {
        nextScene = ForgeSceneDocument.fromJsonString(sceneRaw!);
      } catch (e) {
        errorMsg = 'Erro ao ler motion-forge.scene.json: $e';
      }
    } else if (errorMsg == null) {
      nextScene = ForgeSceneDocument.forTemplate(
        nextTheme.template,
      ).copyWith(palette: nextTheme.palette, format: nextTheme.format);
    }

    if (!mounted || startGeneration != _localEditGeneration) return;
    final nextDuration = ForgeFrameRenderer.resolveDurationSec(nextScene);
    final deliverySwitched = deliveryId != _loadedDeliveryId;
    final sceneJustAppeared = !_hasSceneFile && hasSceneFile;
    final resolvedFormat = hasSceneFile
        ? ForgeFrameRenderer.resolveFormat(nextScene, nextTheme).id
        : ForgeFormat.fromString(nextTheme.format).id;

    setState(() {
      _loadedDeliveryId = deliveryId;
      _loadedScenePath = scenePath;
      _loadedThemePath = themePath;
      _loadedSoundPath = soundPath;
      _loadedSceneMtime = nextSceneMtime;
      _loadedThemeMtime = nextThemeMtime;
      _loadedSoundMtime = nextSoundMtime;
      _theme = nextTheme;
      _sound = nextSound;
      _scene = nextScene;
      _selectedGalleryFormat = resolvedFormat;
      _hasSceneFile = hasSceneFile;
      if (!hasSceneFile) {
        _showTemplateGallery = true;
      } else if (deliverySwitched || sceneJustAppeared) {
        _showTemplateGallery = false;
      }
      _loadError = errorMsg;
      _timeSec = _timeSec.clamp(0.0, nextDuration);
    });

    _refreshDetectedAudio();
  }

  void _refreshDetectedAudio() {
    final audioInputs = ForgeVideoExporter.resolveAudioInputs(
      baseDir: _activeDir,
      sound: _sound,
    );

    if (!mounted) return;
    if (audioInputs.hasVoice != _hasVoiceAudio ||
        audioInputs.hasMusic != _hasMusicAudio) {
      setState(() {
        _hasVoiceAudio = audioInputs.hasVoice;
        _hasMusicAudio = audioInputs.hasMusic;
      });
    }
  }

  static Map<String, dynamic> _previewForFormat(
    Map<String, dynamic> basePreview,
    String formatId,
  ) {
    final resolved = ForgeFormat.fromString(formatId);
    final nextPreview = Map<String, dynamic>.from(basePreview);
    nextPreview['width'] = resolved.draftSize.width.round();
    nextPreview['height'] = resolved.draftSize.height.round();
    return Map<String, dynamic>.unmodifiable(nextPreview);
  }

  Future<void> _createSceneFromTemplate(String templateId) async {
    _cancelPendingSaves();
    _localEditGeneration++;
    final spec = ForgeTemplateRegistry.resolve(templateId);
    final format = ForgeFormat.fromString(_selectedGalleryFormat).id;
    final nextScene = ForgeSceneDocument.forTemplate(
      templateId,
    ).copyWith(format: format);
    final nextTheme = ForgeThemeConfig(
      template: templateId,
      format: format,
      textures: Map<String, bool>.unmodifiable({
        ...ForgeThemeConfig.defaultTextures,
        ...spec.defaultTextures,
      }),
      preview: _previewForFormat(_theme.preview, format),
    ).applyPalettePreset(spec.defaultPalette);

    setState(() {
      _scene = nextScene;
      _theme = nextTheme;
      _selectedGalleryFormat = format;
      _timeSec = 0.0;
      _hasSceneFile = true;
      _showTemplateGallery = false;
      _loadError = null;
      _isSavingScene = true;
      _isSavingTheme = true;
    });

    try {
      final sceneFile = File(_targetSceneFilePath);
      await sceneFile.parent.create(recursive: true);
      await sceneFile.writeAsString(nextScene.toJsonString(), flush: true);
      final sceneMtime = await sceneFile.lastModified();

      final themeFile = File(_targetThemeFilePath);
      await themeFile.parent.create(recursive: true);
      await themeFile.writeAsString(
        SkillConfigParser.serializeThemeJson(nextTheme),
        flush: true,
      );
      final themeMtime = await themeFile.lastModified();

      await ref
          .read(sessionsProvider.notifier)
          .refreshProject(widget.session.id);

      if (!mounted) return;
      setState(() {
        _loadedScenePath = sceneFile.path;
        _loadedThemePath = themeFile.path;
        _loadedSceneMtime = sceneMtime;
        _loadedThemeMtime = themeMtime;
        _isSavingScene = false;
        _isSavingTheme = false;
      });
      _showSnack('Cena "${spec.name}" criada no Estúdio Ao Vivo.');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSavingScene = false;
        _isSavingTheme = false;
      });
      _showSnack('Erro ao criar cena: $e');
    }
  }

  void _onFormatChanged(String format) {
    _localEditGeneration++;
    final resolved = ForgeFormat.fromString(format).id;
    final nextTheme = _theme.copyWith(
      format: resolved,
      preview: _previewForFormat(_theme.preview, resolved),
    );
    final nextScene = _scene.copyWith(format: resolved);

    setState(() {
      _selectedGalleryFormat = resolved;
      _theme = nextTheme;
      _scene = nextScene;
    });

    _scheduleThemeSave();
    if (_hasSceneFile) {
      _scheduleSceneSave();
    }
  }

  void _onSceneEdited(ForgeSceneDocument nextScene) {
    _localEditGeneration++;
    final nextDuration = ForgeFrameRenderer.resolveDurationSec(nextScene);
    setState(() {
      _scene = nextScene;
      _timeSec = _timeSec.clamp(0.0, nextDuration);
      _loadError = null;
    });
    _scheduleSceneSave();
  }

  void _onThemeEdited(ForgeThemeConfig nextTheme) {
    _localEditGeneration++;
    final resolvedFormat = ForgeFormat.fromString(nextTheme.format).id;
    var nextScene = _scene;
    var sceneChanged = false;

    if (nextTheme.palette != _theme.palette) {
      nextScene = nextScene.copyWith(palette: nextTheme.palette);
      sceneChanged = true;
    }
    if (nextScene.format != resolvedFormat) {
      nextScene = nextScene.copyWith(format: resolvedFormat);
      sceneChanged = true;
    }

    setState(() {
      _theme = nextTheme;
      _selectedGalleryFormat = resolvedFormat;
      if (sceneChanged) {
        _scene = nextScene;
      }
    });

    _scheduleThemeSave();
    if (sceneChanged && _hasSceneFile) {
      _scheduleSceneSave();
    }
  }

  void _onSoundEdited(ForgeSoundConfig nextSound) {
    _localEditGeneration++;
    setState(() => _sound = nextSound);
    _scheduleSoundSave();
    _refreshDetectedAudio();
  }

  void _scheduleSceneSave() {
    _sceneSaveTimer?.cancel();
    _sceneSaveTimer = Timer(const Duration(milliseconds: 350), () {
      _sceneSaveTimer = null;
      if (!mounted) return;
      unawaited(_persistSceneFile(_scene));
    });
  }

  void _scheduleThemeSave() {
    _themeSaveTimer?.cancel();
    _themeSaveTimer = Timer(const Duration(milliseconds: 200), () {
      _themeSaveTimer = null;
      if (!mounted) return;
      unawaited(_persistThemeFile(_theme));
    });
  }

  void _scheduleSoundSave() {
    _soundSaveTimer?.cancel();
    _soundSaveTimer = Timer(const Duration(milliseconds: 250), () {
      _soundSaveTimer = null;
      if (!mounted) return;
      unawaited(_persistSoundFile(_sound));
    });
  }

  Future<void> _persistSceneFile(ForgeSceneDocument scene) async {
    setState(() => _isSavingScene = true);
    try {
      final file = File(_targetSceneFilePath);
      await file.parent.create(recursive: true);
      await file.writeAsString(scene.toJsonString(), flush: true);
      final mtime = await file.lastModified();
      if (!mounted) return;
      setState(() {
        _loadedScenePath = file.path;
        _loadedSceneMtime = mtime;
        _hasSceneFile = true;
        _isSavingScene = false;
        _loadError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSavingScene = false);
      _showSnack('Erro ao salvar motion-forge.scene.json: $e');
    }
  }

  Future<void> _persistThemeFile(ForgeThemeConfig theme) async {
    setState(() => _isSavingTheme = true);
    try {
      final file = File(_targetThemeFilePath);
      await file.parent.create(recursive: true);
      await file.writeAsString(
        SkillConfigParser.serializeThemeJson(theme),
        flush: true,
      );
      final mtime = await file.lastModified();
      if (!mounted) return;
      setState(() {
        _loadedThemePath = file.path;
        _loadedThemeMtime = mtime;
        _isSavingTheme = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSavingTheme = false);
      _showSnack('Erro ao salvar motion-forge.theme.json: $e');
    }
  }

  Future<void> _persistSoundFile(ForgeSoundConfig sound) async {
    setState(() => _isSavingSound = true);
    try {
      final file = File(_targetSoundFilePath);
      await file.parent.create(recursive: true);
      await file.writeAsString(
        SkillConfigParser.serializeSoundJson(sound),
        flush: true,
      );
      final mtime = await file.lastModified();
      if (!mounted) return;
      setState(() {
        _loadedSoundPath = file.path;
        _loadedSoundMtime = mtime;
        _isSavingSound = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSavingSound = false);
      _showSnack('Erro ao salvar motion-forge.sound.json: $e');
    }
  }

  void _generateSceneWithAgent() {
    final pty = ref
        .read(sessionsProvider.notifier)
        .getPtyController(widget.session.id);
    if (pty == null || !pty.isRunning) {
      _showSnack('Terminal PTY não está ativo nesta sessão.');
      return;
    }

    pty.writeCommand(
      'Leia o arquivo briefing.md na pasta do projeto e crie motion-forge.scene.json e motion-forge.theme.json na entrega ativa ($_activeDeliveryLabel) seguindo o briefing.',
    );
    _showSnack('Instrução enviada ao agente no terminal.');
  }

  void _askAgentToAdjustScene() {
    final pty = ref
        .read(sessionsProvider.notifier)
        .getPtyController(widget.session.id);
    if (pty == null || !pty.isRunning) {
      _showSnack('Terminal PTY não está ativo nesta sessão.');
      return;
    }

    pty.writeCommand(
      'Leia motion-forge.scene.json e briefing.md na entrega ativa ($_activeDeliveryLabel) e aplique os ajustes solicitados na cena mantendo o padrão visual do Motion Forge.',
    );
    _showSnack('Pedido de ajuste enviado ao agente no terminal.');
  }

  void _onTick(Duration elapsed) {
    if (!_isPlaying) return;
    final prev = _lastTickElapsed;
    _lastTickElapsed = elapsed;
    if (prev == null) return;

    final dt = (elapsed - prev).inMicroseconds / 1000000.0;
    if (dt <= 0) return;

    final duration = ForgeFrameRenderer.resolveDurationSec(_scene);
    var nextTime = _timeSec + dt;
    if (nextTime >= duration) {
      if (_loop && duration > 0) {
        nextTime = nextTime % duration;
      } else {
        nextTime = duration;
        _pause();
      }
    }

    if (mounted) {
      setState(() => _timeSec = nextTime);
    }
  }

  void _togglePlayPause() {
    if (_isPlaying) {
      _pause();
    } else {
      _play();
    }
  }

  void _play() {
    final duration = ForgeFrameRenderer.resolveDurationSec(_scene);
    if (_timeSec >= duration) {
      _timeSec = 0.0;
    }
    _lastTickElapsed = null;
    if (!_ticker.isActive) {
      _ticker.start();
    }
    setState(() => _isPlaying = true);
  }

  void _pause() {
    if (_ticker.isActive) {
      _ticker.stop();
    }
    _lastTickElapsed = null;
    if (mounted) {
      setState(() => _isPlaying = false);
    }
  }

  void _resetPlayback() {
    _pause();
    setState(() => _timeSec = 0.0);
  }

  Future<String?> _resolveFfmpegPath() {
    if (widget.ffmpegPathResolver != null) {
      return widget.ffmpegPathResolver!();
    }
    return widget.exporter.resolveFfmpegPath();
  }

  Future<void> _checkFfmpeg() async {
    final resolved = await _resolveFfmpegPath();
    if (!mounted) return;
    setState(() {
      _ffmpegPath = resolved;
      _checkingFfmpeg = false;
    });
  }

  Future<void> _installFfmpeg() async {
    if (_installingFfmpeg) return;
    setState(() {
      _installingFfmpeg = true;
      _installStage = 'Preparando instalação...';
      _installProgress = null;
    });

    final installer = widget.ffmpegInstaller ?? const FfmpegInstallerService();
    final result = await installer.install(
      onProgress: (progress) {
        if (!mounted) return;
        setState(() {
          _installStage = progress.stage;
          _installProgress = progress.progress;
        });
      },
    );

    if (!mounted) return;
    if (result.installed) {
      final resolved = result.executablePath ?? await _resolveFfmpegPath();
      if (!mounted) return;
      setState(() {
        _installingFfmpeg = false;
        _ffmpegPath = resolved;
        _checkingFfmpeg = false;
        _installStage = '';
        _installProgress = null;
      });
      ref.invalidate(environmentStatusProvider);
      _showSnack(
        'FFmpeg instalado e pronto para exportar MP4!',
        duration: const Duration(seconds: 4),
      );
    } else {
      setState(() {
        _installingFfmpeg = false;
        _installStage = '';
        _installProgress = null;
      });
      _showSnack(
        result.message,
        duration: const Duration(seconds: 5),
      );
    }
  }

  Future<void> _exportMp4() async {
    if (_isExportingMp4) return;
    final isDraft = _renderMode == ForgeRenderMode.draft;
    final fileName = isDraft
        ? '${_scene.template}_draft.mp4'
        : '${_scene.template}.mp4';
    final outputPath = p.join(_activeDir, 'out', fileName);
    final cancelToken = ForgeExportCancellationToken();

    setState(() {
      _isExportingMp4 = true;
      _exportProgress = null;
      _cancelToken = cancelToken;
    });

    try {
      final result = await widget.exporter.exportMp4(
        outputPath: outputPath,
        scene: _scene,
        theme: _theme,
        sound: _sound,
        mode: _renderMode,
        projectDir: _activeDir,
        cancelToken: cancelToken,
        onProgress: (progress) {
          if (mounted) {
            setState(() => _exportProgress = progress);
          }
        },
      );
      await ref
          .read(sessionsProvider.notifier)
          .refreshProject(widget.session.id);
      if (!mounted) return;
      setState(() {
        _isExportingMp4 = false;
        _exportProgress = null;
        _cancelToken = null;
      });
      if (_ffmpegPath == null) {
        unawaited(_checkFfmpeg());
      }
      _showSnack(
        'MP4 exportado (${result.width}×${result.height}): ${p.basename(result.outputPath)}',
      );
    } on ForgeExportException catch (e) {
      if (!mounted) return;
      setState(() {
        _isExportingMp4 = false;
        _exportProgress = null;
        _cancelToken = null;
      });
      final msgLower = e.message.toLowerCase();
      if (msgLower.contains('ffmpeg') &&
          (msgLower.contains('path') || msgLower.contains('não encontrado'))) {
        _showSnack(
          'FFmpeg não encontrado — necessário para exportar MP4.',
          duration: const Duration(seconds: 6),
          action: SnackBarAction(
            label: 'Instalar',
            onPressed: _installFfmpeg,
          ),
        );
      } else {
        _showSnack(e.message, duration: const Duration(seconds: 4));
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isExportingMp4 = false;
        _exportProgress = null;
        _cancelToken = null;
      });
      _showSnack('Erro ao exportar MP4: $e');
    }
  }

  Future<void> _exportPng() async {
    if (_isExportingPng) return;
    setState(() => _isExportingPng = true);
    try {
      final outputPath = p.join(
        _activeDir,
        'out',
        '${_scene.template}_frame.png',
      );
      final file = await widget.exporter.exportFramePng(
        outputPath: outputPath,
        timeSec: _timeSec,
        scene: _scene,
        theme: _theme,
        mode: _renderMode,
      );
      await ref
          .read(sessionsProvider.notifier)
          .refreshProject(widget.session.id);
      if (!mounted) return;
      setState(() => _isExportingPng = false);
      _showSnack('Frame PNG salvo em out/${p.basename(file.path)}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isExportingPng = false);
      _showSnack('Erro ao exportar PNG: $e');
    }
  }

  Future<void> _exportSfxWav() async {
    if (_isExportingWav) return;
    setState(() => _isExportingWav = true);
    try {
      final outputPath = p.join(
        _activeDir,
        'assets',
        'audio',
        '${_scene.template}_sfx.wav',
      );
      final file = await widget.exporter.exportSfxWav(
        outputPath: outputPath,
        scene: _scene,
        sound: _sound,
      );
      await ref
          .read(sessionsProvider.notifier)
          .refreshProject(widget.session.id);
      if (!mounted) return;
      setState(() => _isExportingWav = false);
      _showSnack('SFX WAV salvo em assets/audio/${p.basename(file.path)}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isExportingWav = false);
      _showSnack('Erro ao exportar SFX WAV: $e');
    }
  }

  void _showSnack(
    String message, {
    Duration duration = const Duration(seconds: 2),
    SnackBarAction? action,
  }) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: duration,
          action: action,
        ),
      );
  }

  static String _formatTimecode(double seconds) {
    final safe = seconds.isFinite && seconds > 0 ? seconds : 0.0;
    final totalCentis = (safe * 100).round();
    final mins = totalCentis ~/ 6000;
    final secs = (totalCentis % 6000) ~/ 100;
    final centis = totalCentis % 100;
    return '${mins.toString().padLeft(2, '0')}:'
        '${secs.toString().padLeft(2, '0')}.'
        '${centis.toString().padLeft(2, '0')}';
  }

  String _audioBadgeLabel() {
    final parts = <String>[
      if (_hasVoiceAudio) 'Voz',
      if (_hasMusicAudio) 'Música',
      if (_sound.sfxEnabled) 'SFX',
    ];
    if (parts.isEmpty) return 'Áudio: mudo';
    return 'Áudio: ${parts.join(' + ')}';
  }

  @override
  Widget build(BuildContext context) {
    if (_showTemplateGallery) {
      return TemplateGalleryView(
        hasExistingScene: _hasSceneFile,
        activeDeliveryLabel: _activeDeliveryLabel,
        selectedFormat: _selectedGalleryFormat,
        onFormatChanged: _onFormatChanged,
        onSelectTemplate: _createSceneFromTemplate,
        onGenerateWithAgent: _generateSceneWithAgent,
        onCancel: _hasSceneFile
            ? () => setState(() => _showTemplateGallery = false)
            : null,
      );
    }

    final format = ForgeFrameRenderer.resolveFormat(_scene, _theme);
    final durationSec = ForgeFrameRenderer.resolveDurationSec(_scene);

    return ColoredBox(
      color: MotionForgeColors.bgBase,
      child: Column(
        children: [
          _buildTopBar(format: format),
          if (_loadError != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              color: MotionForgeColors.danger.withValues(alpha: 0.14),
              child: Text(
                _loadError!,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: MotionForgeColors.danger,
                ),
              ),
            ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final showInspector =
                    _inspectorExpanded && constraints.maxWidth >= 520;
                final inspectorWidth = constraints.maxWidth >= 780
                    ? 340.0
                    : (constraints.maxWidth * 0.44).clamp(260.0, 340.0);

                return Row(
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          Expanded(child: _buildViewport(format)),
                          if (!_checkingFfmpeg && _ffmpegPath == null)
                            _buildFfmpegMissingBanner(),
                          _buildBottomBar(durationSec),
                        ],
                      ),
                    ),
                    if (showInspector)
                      Container(
                        width: inspectorWidth,
                        decoration: const BoxDecoration(
                          border: Border(
                            left: BorderSide(color: MotionForgeColors.border),
                          ),
                        ),
                        child: SceneInspectorPanel(
                          session: widget.session,
                          delivery: widget.session.activeDelivery,
                          scene: _scene,
                          theme: _theme,
                          sound: _sound,
                          onSceneChanged: _onSceneEdited,
                          onThemeChanged: _onThemeEdited,
                          onSoundChanged: _onSoundEdited,
                          onChangeTemplate: () => setState(() {
                            _selectedGalleryFormat =
                                ForgeFrameRenderer.resolveFormat(
                                  _scene,
                                  _theme,
                                ).id;
                            _showTemplateGallery = true;
                          }),
                          onAskAgentAdjust: _askAgentToAdjustScene,
                          isSavingScene: _isSavingScene,
                          isSavingTheme: _isSavingTheme,
                          isSavingSound: _isSavingSound,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar({required ForgeFormat format}) {
    final spec = ForgeTemplateRegistry.resolve(_scene.template);
    final draftSize = format.draftSize;
    final finalSize = format.baseSize;
    final draftLabel =
        'Draft ${draftSize.width.round()}×${draftSize.height.round()}';
    final finalLabel =
        'Final ${finalSize.width.round()}×${finalSize.height.round()}';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: const BoxDecoration(
        color: MotionForgeColors.bgSurface,
        border: Border(
          bottom: BorderSide(color: MotionForgeColors.border),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  height: 28,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: MotionForgeColors.accentGlow,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                      color: MotionForgeColors.accent.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.movie_filter_outlined,
                        size: 13,
                        color: MotionForgeColors.accent,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        spec.name,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: MotionForgeColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: MotionForgeColors.textPrimary,
                    side: const BorderSide(
                      color: MotionForgeColors.borderStrong,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    minimumSize: const Size(0, 28),
                    textStyle: const TextStyle(fontSize: 11.5),
                  ),
                  onPressed: () => setState(() {
                    _selectedGalleryFormat = ForgeFrameRenderer.resolveFormat(
                      _scene,
                      _theme,
                    ).id;
                    _showTemplateGallery = true;
                  }),
                  icon: const Icon(Icons.grid_view_rounded, size: 13),
                  label: const Text('Trocar modelo'),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: MotionForgeColors.textPrimary,
                    side: const BorderSide(
                      color: MotionForgeColors.borderStrong,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    minimumSize: const Size(0, 28),
                    textStyle: const TextStyle(fontSize: 11.5),
                  ),
                  onPressed: _askAgentToAdjustScene,
                  icon: const Icon(
                    Icons.auto_awesome_outlined,
                    size: 13,
                    color: MotionForgeColors.accent,
                  ),
                  label: const Text('Ajustar com Agente'),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: MotionForgeColors.bgElevated,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: MotionForgeColors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ModeChip(
                        key: const Key('canvas_format_vertical'),
                        label: '9:16',
                        selected: format == ForgeFormat.vertical,
                        onTap: () => _onFormatChanged('vertical'),
                      ),
                      _ModeChip(
                        key: const Key('canvas_format_square'),
                        label: '1:1',
                        selected: format == ForgeFormat.square,
                        onTap: () => _onFormatChanged('square'),
                      ),
                      _ModeChip(
                        key: const Key('canvas_format_horizontal'),
                        label: '16:9',
                        selected: format == ForgeFormat.horizontal,
                        onTap: () => _onFormatChanged('horizontal'),
                      ),
                    ],
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: MotionForgeColors.bgElevated,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: MotionForgeColors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ModeChip(
                        label: draftLabel,
                        selected: _renderMode == ForgeRenderMode.draft,
                        onTap: () =>
                            setState(() => _renderMode = ForgeRenderMode.draft),
                      ),
                      _ModeChip(
                        label: finalLabel,
                        selected: _renderMode == ForgeRenderMode.finalRender,
                        onTap: () => setState(
                          () => _renderMode = ForgeRenderMode.finalRender,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            key: const Key('canvas_toggle_inspector_button'),
            tooltip: _inspectorExpanded
                ? 'Recolher inspetor'
                : 'Expandir inspetor',
            visualDensity: VisualDensity.compact,
            onPressed: () =>
                setState(() => _inspectorExpanded = !_inspectorExpanded),
            icon: Icon(
              _inspectorExpanded
                  ? Icons.view_sidebar_rounded
                  : Icons.view_sidebar_outlined,
              size: 18,
              color: _inspectorExpanded
                  ? MotionForgeColors.accent
                  : MotionForgeColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildViewport(ForgeFormat format) {
    final aspect = format.baseSize.width / format.baseSize.height;

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Center(
        child: AspectRatio(
          aspectRatio: aspect,
          child: Container(
            decoration: BoxDecoration(
              color: MotionForgeColors.bgSurface,
              border: Border.all(color: MotionForgeColors.borderStrong),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x55000000),
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: ClipRect(
              child: CustomPaint(
                painter: _ForgeScenePainter(
                  timeSec: _timeSec,
                  scene: _scene,
                  theme: _theme,
                  mode: _renderMode,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFfmpegMissingBanner() {
    return Container(
      key: const Key('canvas_ffmpeg_missing_banner'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: MotionForgeColors.warning.withValues(alpha: 0.10),
        border: Border(
          top: BorderSide(
            color: MotionForgeColors.warning.withValues(alpha: 0.35),
          ),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 16,
            color: MotionForgeColors.warning,
          ),
          const SizedBox(width: 8),
          if (_installingFfmpeg)
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      _installStage.isNotEmpty
                          ? _installStage
                          : 'Instalando FFmpeg...',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: MotionForgeColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 110,
                    child: LinearProgressIndicator(
                      value: _installProgress,
                      minHeight: 4,
                      backgroundColor: MotionForgeColors.bgElevated,
                      color: MotionForgeColors.warning,
                    ),
                  ),
                  if (_installProgress != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      '${(_installProgress! * 100).round()}%',
                      style: GoogleFonts.jetBrainsMono(
                        fontSize: 11,
                        color: MotionForgeColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            )
          else ...[
            const Expanded(
              child: Text(
                'FFmpeg não encontrado — necessário para exportar MP4',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: MotionForgeColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: MotionForgeColors.warning,
                foregroundColor: MotionForgeColors.bgBase,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                minimumSize: const Size(0, 28),
                textStyle: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onPressed: _installFfmpeg,
              icon: const Icon(Icons.download_rounded, size: 14),
              label: const Text('Instalar FFmpeg'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBottomBar(double durationSec) {
    final safeDuration = durationSec > 0 ? durationSec : 1.0;
    final clampedTime = _timeSec.clamp(0.0, safeDuration);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: const BoxDecoration(
        color: MotionForgeColors.bgSurface,
        border: Border(
          top: BorderSide(color: MotionForgeColors.border),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: _isPlaying ? 'Pausar' : 'Reproduzir',
                visualDensity: VisualDensity.compact,
                onPressed: _togglePlayPause,
                icon: Icon(
                  _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 20,
                  color: MotionForgeColors.accent,
                ),
              ),
              IconButton(
                tooltip: 'Reiniciar (0.0s)',
                visualDensity: VisualDensity.compact,
                onPressed: _resetPlayback,
                icon: const Icon(
                  Icons.replay_rounded,
                  size: 17,
                  color: MotionForgeColors.textSecondary,
                ),
              ),
              IconButton(
                tooltip: _loop ? 'Loop ativo' : 'Loop desativado',
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _loop = !_loop),
                icon: Icon(
                  Icons.repeat_rounded,
                  size: 17,
                  color: _loop
                      ? MotionForgeColors.accent
                      : MotionForgeColors.textMuted,
                ),
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 6,
                    ),
                    activeTrackColor: MotionForgeColors.accent,
                    inactiveTrackColor: MotionForgeColors.borderStrong,
                    thumbColor: MotionForgeColors.textPrimary,
                    overlayColor: MotionForgeColors.accentGlow,
                  ),
                  child: Slider(
                    value: clampedTime,
                    min: 0.0,
                    max: safeDuration,
                    onChanged: (value) {
                      _lastTickElapsed = null;
                      setState(() => _timeSec = value);
                    },
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${_formatTimecode(clampedTime)} / ${_formatTimecode(safeDuration)}',
                style: GoogleFonts.jetBrainsMono(
                  fontSize: 11.5,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: MotionForgeColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              if (_isExportingMp4) ...[
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: LinearProgressIndicator(
                          value: _exportProgress?.progress,
                          minHeight: 5,
                          backgroundColor: MotionForgeColors.bgElevated,
                          color: MotionForgeColors.accent,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _exportProgress == null
                            ? 'Preparando...'
                            : '${_exportProgress!.currentFrame}/${_exportProgress!.totalFrames}',
                        style: GoogleFonts.jetBrainsMono(
                          fontSize: 11,
                          color: MotionForgeColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: MotionForgeColors.danger,
                          side: const BorderSide(
                            color: MotionForgeColors.danger,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          minimumSize: const Size(0, 28),
                          textStyle: const TextStyle(fontSize: 11.5),
                        ),
                        onPressed: () => _cancelToken?.cancel(),
                        child: const Text('Cancelar'),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                Container(
                  key: const Key('canvas_audio_badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: MotionForgeColors.bgElevated,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: MotionForgeColors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _hasVoiceAudio || _hasMusicAudio || _sound.sfxEnabled
                            ? Icons.volume_up_outlined
                            : Icons.volume_off_outlined,
                        size: 13,
                        color: _hasVoiceAudio || _hasMusicAudio
                            ? MotionForgeColors.accent
                            : MotionForgeColors.textMuted,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        _audioBadgeLabel(),
                        style: const TextStyle(
                          fontSize: 11,
                          color: MotionForgeColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
              ],
              const SizedBox(width: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: MotionForgeColors.textPrimary,
                      side: const BorderSide(
                        color: MotionForgeColors.borderStrong,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      minimumSize: const Size(0, 32),
                      textStyle: const TextStyle(fontSize: 12),
                    ),
                    onPressed: _isExportingWav ? null : _exportSfxWav,
                    icon: const Icon(Icons.graphic_eq_outlined, size: 15),
                    label: Text(_isExportingWav ? 'Gerando...' : 'SFX WAV'),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: MotionForgeColors.textPrimary,
                      side: const BorderSide(
                        color: MotionForgeColors.borderStrong,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      minimumSize: const Size(0, 32),
                      textStyle: const TextStyle(fontSize: 12),
                    ),
                    onPressed: _isExportingPng ? null : _exportPng,
                    icon: const Icon(Icons.image_outlined, size: 15),
                    label: Text(_isExportingPng ? 'Salvando...' : 'PNG'),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: MotionForgeColors.accent,
                      foregroundColor: MotionForgeColors.textPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 7,
                      ),
                      minimumSize: const Size(0, 32),
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onPressed: _isExportingMp4 ? null : _exportMp4,
                    icon: const Icon(Icons.movie_outlined, size: 15),
                    label: const Text('Exportar MP4'),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ForgeScenePainter extends CustomPainter {
  const _ForgeScenePainter({
    required this.timeSec,
    required this.scene,
    required this.theme,
    required this.mode,
  });

  final double timeSec;
  final ForgeSceneDocument scene;
  final ForgeThemeConfig theme;
  final ForgeRenderMode mode;

  @override
  void paint(Canvas canvas, Size size) {
    ForgeFrameRenderer.paintFrame(
      canvas,
      size,
      timeSec,
      scene: scene,
      theme: theme,
      mode: mode,
    );
  }

  @override
  bool shouldRepaint(covariant _ForgeScenePainter oldDelegate) {
    return oldDelegate.timeSec != timeSec ||
        oldDelegate.scene != scene ||
        oldDelegate.theme != theme ||
        oldDelegate.mode != mode;
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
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
        height: 26,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? MotionForgeColors.accentGlow : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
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
