import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path/path.dart' as p;

import '../../models/harness_info.dart';
import '../../models/project_session.dart';
import '../../providers/sessions_provider.dart';
import '../../services/session_persistence_service.dart';
import '../../theme/motion_forge_theme.dart';
import '../common/harness_icon.dart';

/// Launcher screen for configuring a new project session and selecting an AI harness.
class NewSessionView extends ConsumerStatefulWidget {
  const NewSessionView({super.key});

  @override
  ConsumerState<NewSessionView> createState() => _NewSessionViewState();
}

class _NewSessionViewState extends ConsumerState<NewSessionView> {
  static const String _defaultWorkspaceDir = r'C:\Users\nathan.lima\Projetos';

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _pathController = TextEditingController();

  String? _selectedHarnessId;
  String? _validationError;
  bool _isStarting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _pathController.dispose();
    super.dispose();
  }

  Future<void> _pickFolder() async {
    final currentText = _pathController.text.trim();
    final initialDir = currentText.isNotEmpty && Directory(currentText).existsSync()
        ? currentText
        : (Directory(_defaultWorkspaceDir).existsSync()
            ? _defaultWorkspaceDir
            : null);

    final selectedUri = await FilePicker.pickDirectory(
      dialogTitle: 'Escolher pasta de trabalho',
      initialDirectory: initialDir,
    );
    if (selectedUri == null || !mounted) return;

    final resolvedPath = p.normalize(selectedUri.toFilePath());
    setState(() {
      _pathController.text = resolvedPath;
      _validationError = null;
      if (_nameController.text.trim().isEmpty) {
        final folderName = p.basename(resolvedPath);
        if (folderName.isNotEmpty) {
          _nameController.text = folderName;
        }
      }
    });
  }

  HarnessInfo? _resolveSelectedHarness(List<HarnessInfo> harnesses) {
    if (harnesses.isEmpty) return null;

    if (_selectedHarnessId != null) {
      for (final h in harnesses) {
        if (h.id == _selectedHarnessId && h.isInstalled) {
          return h;
        }
      }
    }

    const priorityOrder = [
      HarnessKind.claude,
      HarnessKind.agy,
      HarnessKind.codex,
      HarnessKind.powershell,
      HarnessKind.gemini,
    ];

    for (final kind in priorityOrder) {
      for (final h in harnesses) {
        if (h.kind == kind && h.isInstalled) {
          return h;
        }
      }
    }

    for (final h in harnesses) {
      if (h.isInstalled) return h;
    }
    return null;
  }

  Future<void> _startSession(List<HarnessInfo> harnesses) async {
    if (_isStarting) return;

    final selectedHarness = _resolveSelectedHarness(harnesses);
    if (selectedHarness == null) {
      setState(() {
        _validationError =
            'Nenhum harness disponível. Recarregue a detecção ou verifique seu ambiente.';
      });
      return;
    }

    final rawPath = _pathController.text.trim();
    final resolvedPath = rawPath.isEmpty
        ? _defaultWorkspaceDir
        : p.normalize(rawPath);

    if (!Directory(resolvedPath).existsSync()) {
      setState(() {
        _validationError = 'A pasta "$resolvedPath" não existe.';
      });
      return;
    }

    final rawName = _nameController.text.trim();
    final baseName = p.basename(resolvedPath);
    final resolvedName = rawName.isNotEmpty
        ? rawName
        : (baseName.isNotEmpty ? baseName : 'Nova Sessão');

    setState(() {
      _isStarting = true;
      _validationError = null;
    });

    try {
      await ref.read(sessionsProvider.notifier).createSession(
            name: resolvedName,
            projectPath: resolvedPath,
            harness: selectedHarness,
          );
    } finally {
      if (mounted) {
        setState(() => _isStarting = false);
      }
    }
  }

  ProjectSession? _findOpenSessionByPath(
    List<ProjectSession> sessions,
    String projectPath,
  ) {
    final targetKey = PersistedWorkspace.normalizePathKey(projectPath);
    for (final session in sessions) {
      if (PersistedWorkspace.normalizePathKey(session.projectPath) ==
          targetKey) {
        return session;
      }
    }
    return null;
  }

  HarnessInfo? _resolveHarnessForRecent(
    HarnessKind kind,
    List<HarnessInfo> harnesses,
  ) {
    for (final h in harnesses) {
      if (h.kind == kind && h.isInstalled) {
        return h;
      }
    }
    return _resolveSelectedHarness(harnesses);
  }

  Future<void> _openRecentProject(
    PersistedSessionRecord record,
    List<HarnessInfo> harnesses,
    List<ProjectSession> openSessions,
  ) async {
    if (_isStarting) return;

    final alreadyOpen = _findOpenSessionByPath(openSessions, record.projectPath);
    if (alreadyOpen != null) {
      ref.read(sessionsProvider.notifier).selectSession(alreadyOpen.id);
      return;
    }

    final normalizedPath = p.normalize(record.projectPath);
    if (!Directory(normalizedPath).existsSync()) {
      setState(() {
        _validationError = 'A pasta "$normalizedPath" não existe mais.';
      });
      return;
    }

    final targetHarness = _resolveHarnessForRecent(record.harnessKind, harnesses);
    if (targetHarness == null) {
      setState(() {
        _validationError =
            'Nenhum harness disponível. Recarregue a detecção ou verifique seu ambiente.';
      });
      return;
    }

    setState(() {
      _isStarting = true;
      _validationError = null;
    });

    try {
      await ref.read(sessionsProvider.notifier).createSession(
            name: record.name,
            projectPath: normalizedPath,
            harness: targetHarness,
            activeTab: record.activeTab,
            favoriteMediaIds: record.favoriteMediaIds.toSet(),
            voicePreferences: record.voicePreferences,
            commandHistory: record.commandHistory,
          );
    } finally {
      if (mounted) {
        setState(() => _isStarting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final harnessesAsync = ref.watch(harnessesProvider);
    final harnesses = harnessesAsync.asData?.value ?? const <HarnessInfo>[];
    final activeHarness = _resolveSelectedHarness(harnesses);
    final sessionsState = ref.watch(sessionsProvider);
    final recentProjects = sessionsState.recentProjects;

    return Container(
      color: MotionForgeColors.bgBase,
      alignment: Alignment.center,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 36),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: MotionForgeColors.bgSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: MotionForgeColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                _HeaderSection(),
                if (recentProjects.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  _RecentProjectsSection(
                    recentProjects: recentProjects,
                    openSessions: sessionsState.sessions,
                    onSelect: (record) => _openRecentProject(
                      record,
                      harnesses,
                      sessionsState.sessions,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 4,
                      child: _LabeledField(
                        label: 'Nome do Projeto',
                        child: TextField(
                          controller: _nameController,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: MotionForgeColors.textPrimary,
                          ),
                          decoration: const InputDecoration(
                            hintText: 'Ex: Campanha EJC',
                          ),
                          onChanged: (_) {
                            if (_validationError != null) {
                              setState(() => _validationError = null);
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 6,
                      child: _LabeledField(
                        label: 'Pasta de Trabalho',
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _pathController,
                                style: GoogleFonts.jetBrainsMono(
                                  fontSize: 12.5,
                                  color: MotionForgeColors.textPrimary,
                                ),
                                decoration: const InputDecoration(
                                  hintText: _defaultWorkspaceDir,
                                ),
                                onChanged: (_) {
                                  if (_validationError != null) {
                                    setState(() => _validationError = null);
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              height: 42,
                              child: OutlinedButton.icon(
                                onPressed: _pickFolder,
                                icon: const Icon(
                                  Icons.folder_open_outlined,
                                  size: 16,
                                ),
                                label: const Text('Escolher Pasta'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor:
                                      MotionForgeColors.textPrimary,
                                  backgroundColor: MotionForgeColors.bgElevated,
                                  side: const BorderSide(
                                    color: MotionForgeColors.borderStrong,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Harness de IA / Shell',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: MotionForgeColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Selecione qual CLI será iniciada no terminal integrado',
                          style: TextStyle(
                            fontSize: 12,
                            color: MotionForgeColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    TextButton.icon(
                      onPressed: harnessesAsync.isLoading
                          ? null
                          : () => ref.read(harnessesProvider.notifier).refresh(),
                      icon: harnessesAsync.isLoading
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: MotionForgeColors.accent,
                              ),
                            )
                          : const Icon(Icons.refresh, size: 15),
                      label: const Text('Recarregar detecção'),
                      style: TextButton.styleFrom(
                        foregroundColor: MotionForgeColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                harnessesAsync.when(
                  loading: () => const SizedBox(
                    height: 170,
                    child: Center(
                      child: CircularProgressIndicator(
                        color: MotionForgeColors.accent,
                      ),
                    ),
                  ),
                  error: (error, _) => Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: MotionForgeColors.bgElevated,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: MotionForgeColors.danger.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Text(
                      'Erro ao detectar harnesses: $error',
                      style: const TextStyle(
                        color: MotionForgeColors.danger,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  data: (items) => GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 1.85,
                    ),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final harness = items[index];
                      final isSelected = activeHarness?.id == harness.id;
                      return _HarnessCard(
                        harness: harness,
                        isSelected: isSelected,
                        onTap: harness.isInstalled
                            ? () {
                                setState(() {
                                  _selectedHarnessId = harness.id;
                                  _validationError = null;
                                });
                              }
                            : null,
                      );
                    },
                  ),
                ),
                if (_validationError != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: MotionForgeColors.danger.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: MotionForgeColors.danger.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 16,
                          color: MotionForgeColors.danger,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _validationError!,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: MotionForgeColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 26),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    FilledButton.icon(
                      onPressed: activeHarness == null || _isStarting
                          ? null
                          : () => _startSession(harnesses),
                      icon: _isStarting
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: MotionForgeColors.textPrimary,
                              ),
                            )
                          : const Icon(Icons.play_arrow_rounded, size: 19),
                      label: Text(
                        _isStarting ? 'Iniciando...' : 'Iniciar Sessão',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: MotionForgeColors.accent,
                        foregroundColor: MotionForgeColors.textPrimary,
                        disabledBackgroundColor: MotionForgeColors.bgHover,
                        disabledForegroundColor: MotionForgeColors.textMuted,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: MotionForgeColors.borderStrong),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: Image.asset(
              'assets/images/app_icon.png',
              width: 44,
              height: 44,
              fit: BoxFit.cover,
            ),
          ),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Nova Sessão de Motion Design',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: MotionForgeColors.textPrimary,
                ),
              ),
              SizedBox(height: 3),
              Text(
                'Configure o workspace e escolha o agente CLI para trabalhar com preview ao vivo.',
                style: TextStyle(
                  fontSize: 13,
                  color: MotionForgeColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({
    required this.label,
    required this.child,
  });

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: MotionForgeColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}

class _HarnessCard extends StatefulWidget {
  const _HarnessCard({
    required this.harness,
    required this.isSelected,
    required this.onTap,
  });

  final HarnessInfo harness;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  State<_HarnessCard> createState() => _HarnessCardState();
}

class _HarnessCardState extends State<_HarnessCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final harness = widget.harness;
    final installed = harness.isInstalled;
    final isSelected = widget.isSelected && installed;
    final iconColor = _iconColor(harness.kind, installed);

    return MouseRegion(
      cursor: installed
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) {
        if (installed) setState(() => _hovered = true);
      },
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 140),
          opacity: installed ? 1.0 : 0.48,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isSelected
                  ? MotionForgeColors.bgHover
                  : (_hovered
                      ? MotionForgeColors.bgHover.withValues(alpha: 0.65)
                      : MotionForgeColors.bgElevated),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isSelected
                    ? MotionForgeColors.accent
                    : (_hovered
                        ? MotionForgeColors.borderStrong
                        : MotionForgeColors.border),
                width: isSelected ? 1.5 : 1,
              ),
              boxShadow: isSelected
                  ? const [
                      BoxShadow(
                        color: MotionForgeColors.accentGlow,
                        blurRadius: 16,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: iconColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: iconColor.withValues(alpha: 0.32),
                        ),
                      ),
                      child: Center(
                        child: HarnessIcon(
                          kind: harness.kind,
                          size: 18,
                        ),
                      ),
                    ),
                    _StatusBadge(isInstalled: installed),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      harness.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: MotionForgeColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      installed
                          ? (harness.version ?? harness.subtitle)
                          : harness.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.jetBrainsMono(
                        fontSize: 11.5,
                        color: MotionForgeColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Color _iconColor(HarnessKind kind, bool installed) {
    if (!installed) return MotionForgeColors.textMuted;
    switch (kind) {
      case HarnessKind.claude:
        return const Color(0xFFF59E0B);
      case HarnessKind.agy:
        return MotionForgeColors.accent;
      case HarnessKind.codex:
        return const Color(0xFF10B981);
      case HarnessKind.gemini:
        return const Color(0xFF3B82F6);
      case HarnessKind.powershell:
        return const Color(0xFF06B6D4);
    }
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.isInstalled});

  final bool isInstalled;

  @override
  Widget build(BuildContext context) {
    final color = isInstalled
        ? MotionForgeColors.success
        : MotionForgeColors.textMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: color.withValues(alpha: 0.35),
        ),
      ),
      child: Text(
        isInstalled ? 'Instalado' : 'Não encontrado',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _RecentProjectsSection extends StatelessWidget {
  const _RecentProjectsSection({
    required this.recentProjects,
    required this.openSessions,
    required this.onSelect,
  });

  final List<PersistedSessionRecord> recentProjects;
  final List<ProjectSession> openSessions;
  final void Function(PersistedSessionRecord record) onSelect;

  bool _isProjectOpen(String projectPath) {
    final targetKey = PersistedWorkspace.normalizePathKey(projectPath);
    for (final session in openSessions) {
      if (PersistedWorkspace.normalizePathKey(session.projectPath) ==
          targetKey) {
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: MotionForgeColors.bgElevated.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: MotionForgeColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.history_rounded,
                size: 14,
                color: MotionForgeColors.textSecondary,
              ),
              SizedBox(width: 6),
              Text(
                'Projetos Recentes',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: MotionForgeColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final record in recentProjects)
                _RecentProjectChip(
                  record: record,
                  isOpen: _isProjectOpen(record.projectPath),
                  onTap: () => onSelect(record),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecentProjectChip extends StatefulWidget {
  const _RecentProjectChip({
    required this.record,
    required this.isOpen,
    required this.onTap,
  });

  final PersistedSessionRecord record;
  final bool isOpen;
  final VoidCallback onTap;

  @override
  State<_RecentProjectChip> createState() => _RecentProjectChipState();
}

class _RecentProjectChipState extends State<_RecentProjectChip> {
  bool _hovered = false;

  static String _summarizePath(String fullPath) {
    final normalized = p.normalize(fullPath);
    final parts = p.split(normalized).where((s) => s.isNotEmpty).toList();
    if (parts.length <= 2) return normalized;
    return '...${Platform.pathSeparator}${parts[parts.length - 2]}${Platform.pathSeparator}${parts.last}';
  }

  @override
  Widget build(BuildContext context) {
    final record = widget.record;
    return Tooltip(
      message: record.projectPath,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            constraints: const BoxConstraints(maxWidth: 232),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: _hovered
                  ? MotionForgeColors.bgHover
                  : MotionForgeColors.bgSurface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: widget.isOpen
                    ? MotionForgeColors.accent.withValues(alpha: 0.65)
                    : (_hovered
                        ? MotionForgeColors.borderStrong
                        : MotionForgeColors.border),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                HarnessIcon(kind: record.harnessKind, size: 15),
                const SizedBox(width: 8),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              record.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: MotionForgeColors.textPrimary,
                              ),
                            ),
                          ),
                          if (widget.isOpen) ...[
                            const SizedBox(width: 6),
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: MotionForgeColors.accent,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 1),
                      Text(
                        _summarizePath(record.projectPath),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.jetBrainsMono(
                          fontSize: 10.5,
                          color: MotionForgeColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
