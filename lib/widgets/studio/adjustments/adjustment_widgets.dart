import 'package:flutter/material.dart';

import '../../../theme/motion_forge_theme.dart';

/// Displays a floating snackbar message from an Adjustments section.
void showAdjustmentSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
}

/// Labeled form field wrapper used across Adjustments sections.
class AdjustmentLabeledField extends StatelessWidget {
  const AdjustmentLabeledField({
    super.key,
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
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: MotionForgeColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}

/// Dark-themed dropdown button used across Adjustments sections.
class AdjustmentDarkDropdown<T> extends StatelessWidget {
  const AdjustmentDarkDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.hint,
  });

  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;
  final Widget? hint;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: MotionForgeColors.bgSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: MotionForgeColors.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          hint: hint,
          dropdownColor: MotionForgeColors.bgElevated,
          iconEnabledColor: MotionForgeColors.textSecondary,
          style: const TextStyle(
            fontSize: 13,
            color: MotionForgeColors.textPrimary,
          ),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

/// Slider control with label and tabular-figure readout.
class AdjustmentSliderRow extends StatelessWidget {
  const AdjustmentSliderRow({
    super.key,
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: MotionForgeColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              valueText,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
                color: MotionForgeColors.accent,
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            activeTrackColor: MotionForgeColors.accent,
            inactiveTrackColor: MotionForgeColors.borderStrong,
            thumbColor: MotionForgeColors.textPrimary,
            overlayColor: MotionForgeColors.accentGlow,
          ),
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}

/// Toggle switch row with optional subtitle and trailing status badge.
class AdjustmentSwitchRow extends StatelessWidget {
  const AdjustmentSwitchRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.trailingBadge,
  });

  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Widget? trailingBadge;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    if (trailingBadge != null) ...[
                      const SizedBox(width: 8),
                      trailingBadge!,
                    ],
                  ],
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      fontSize: 11,
                      color: MotionForgeColors.textMuted,
                    ),
                  ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: Colors.white,
            activeTrackColor: MotionForgeColors.accent,
          ),
        ],
      ),
    );
  }
}

/// Colored pill badge used for environment and capability indicators.
class AdjustmentStatusBadge extends StatelessWidget {
  const AdjustmentStatusBadge({
    super.key,
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

/// Placeholder card displayed when a project config file is missing or unreadable.
class MissingConfigState extends StatelessWidget {
  const MissingConfigState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onReload,
    this.primaryLabel,
    this.primaryIcon,
    this.onPrimaryAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onReload;
  final String? primaryLabel;
  final IconData? primaryIcon;
  final VoidCallback? onPrimaryAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: MotionForgeColors.bgSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: MotionForgeColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 32, color: MotionForgeColors.textMuted),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: MotionForgeColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  if (primaryLabel != null && onPrimaryAction != null)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: MotionForgeColors.accent,
                        foregroundColor: MotionForgeColors.textPrimary,
                      ),
                      onPressed: onPrimaryAction,
                      icon: Icon(primaryIcon ?? Icons.add, size: 16),
                      label: Text(primaryLabel!),
                    ),
                  OutlinedButton.icon(
                    onPressed: onReload,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Recarregar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
