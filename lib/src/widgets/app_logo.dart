import 'package:flutter/material.dart';

class AppLogo extends StatelessWidget {
  const AppLogo({this.compact = false, super.key});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final iconSize = compact ? 22.0 : 34.0;
    final boxSize = compact ? 40.0 : 58.0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: colorScheme.primary,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: colorScheme.primary.withValues(alpha: 0.22),
                blurRadius: 18,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: SizedBox.square(
            dimension: boxSize,
            child: Icon(
              Icons.center_focus_strong,
              color: Colors.white,
              size: iconSize,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          'FindU',
          style:
              (compact
                      ? Theme.of(context).textTheme.titleLarge
                      : Theme.of(context).textTheme.displaySmall)
                  ?.copyWith(fontWeight: FontWeight.w900, letterSpacing: 0),
        ),
      ],
    );
  }
}
