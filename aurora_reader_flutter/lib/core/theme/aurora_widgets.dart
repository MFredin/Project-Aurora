import 'package:flutter/material.dart';
import 'aurora_theme.dart';

class AuroraCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final double blurAmount;

  const AuroraCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.blurAmount = 8,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: padding ?? const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AuroraColors.surface,
          borderRadius: BorderRadius.circular(RavnoryTokens.radiusCard),
          border: Border.all(color: AuroraColors.border),
        ),
        child: child,
      ),
    );
  }
}

class AuroraButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  /// Fill override. Defaults to the accent.
  final LinearGradient? gradient;
  final IconData? icon;
  final bool compact;

  const AuroraButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.gradient,
    this.icon,
    this.compact = false,
  });

  @override
  State<AuroraButton> createState() => _AuroraButtonState();
}

class _AuroraButtonState extends State<AuroraButton> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onPressed == null;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      cursor: disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: EdgeInsets.symmetric(
            horizontal: widget.compact ? 16 : 24,
            vertical: widget.compact ? 10 : 14,
          ),
          decoration: BoxDecoration(
            gradient: disabled ? null : widget.gradient,
            color: disabled
                ? AuroraColors.surfaceElevated
                : widget.gradient == null
                    ? AuroraColors.auroraTeal
                    : null,
            borderRadius: BorderRadius.circular(RavnoryTokens.radiusPill),
          ),
          transform: _hovering && !disabled
              ? (Matrix4.identity()..scale(1.02))
              : Matrix4.identity(),
          transformAlignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon,
                    color: disabled
                        ? AuroraColors.textTertiary
                        : AuroraColors.onAccent,
                    size: 18),
                const SizedBox(width: 8),
              ],
              Text(
                widget.label,
                style: TextStyle(
                  color: disabled
                      ? AuroraColors.textTertiary
                      : AuroraColors.onAccent,
                  fontWeight: FontWeight.w600,
                  fontSize: widget.compact ? 13 : 15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AuroraBackground extends StatelessWidget {
  final Widget child;

  const AuroraBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: AuroraColors.deepSpace, child: child);
}

class AuroraFilterChip extends StatefulWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const AuroraFilterChip({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<AuroraFilterChip> createState() => _AuroraFilterChipState();
}

class _AuroraFilterChipState extends State<AuroraFilterChip> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            gradient: widget.isSelected ? AuroraColors.accentGradient : null,
            color: widget.isSelected
                ? null
                : _hovering
                    ? AuroraColors.surfaceElevated
                    : AuroraColors.surface.withOpacity(0.5),
            borderRadius: BorderRadius.circular(8),
            border: widget.isSelected
                ? null
                : Border.all(
                    color: _hovering
                        ? AuroraColors.textSecondary
                        : AuroraColors.border,
                    width: 0.5,
                  ),
          ),
          child: Text(
            widget.label,
            style: TextStyle(
              color: widget.isSelected
                  ? AuroraColors.onAccent
                  : AuroraColors.textSecondary,
              fontWeight: FontWeight.w500,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }
}
