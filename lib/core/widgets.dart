import 'package:flutter/material.dart';

import 'theme.dart';

/// Round back button used in screen headers.
class BackCircleButton extends StatelessWidget {
  const BackCircleButton({super.key, this.icon = Icons.arrow_back, this.tooltip = 'Back', this.onPressed});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        icon: Icon(icon),
        tooltip: tooltip,
        onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
      );
}

/// An emoji on a pastel circle: contact and scene avatars.
class PastelAvatar extends StatelessWidget {
  const PastelAvatar({super.key, required this.emoji, required this.color, this.size = 52});
  final String emoji;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Text(emoji, style: TextStyle(fontSize: size * 0.5, height: 1)),
      );
}

/// A small rounded label: levels, characters, stats.
class Pill extends StatelessWidget {
  const Pill({super.key, required this.label, this.leading, this.color, this.foreground, this.onTap});
  final String label;
  final Widget? leading;
  final Color? color;
  final Color? foreground;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fg = foreground ?? AppColors.text;
    return Material(
      color: color ?? AppColors.surfaceHigh,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading != null) ...[
                IconTheme.merge(data: IconThemeData(size: 16, color: fg), child: leading!),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: Theme.of(context)
                    .textTheme
                    .labelLarge
                    ?.copyWith(color: fg, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Centered message with a retry button, for screens that failed to load.
class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('😕', style: TextStyle(fontSize: 44)),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
              ),
              const SizedBox(height: 20),
              OutlinedButton(
                onPressed: onRetry,
                style: OutlinedButton.styleFrom(minimumSize: const Size(160, 48)),
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
}
