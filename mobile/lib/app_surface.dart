import 'package:flutter/material.dart';

/// Reusable, content-driven surface. Dimensions and styling remain caller-owned.
class AppSurface extends StatelessWidget {
  const AppSurface({super.key, required this.child, this.padding,
    this.radius, this.color, this.borderColor, this.onTap, this.margin});

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final BorderRadiusGeometry? radius;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: color ?? scheme.surfaceContainer,
        borderRadius: radius ?? BorderRadius.circular(18),
        border: Border.all(color: borderColor ?? scheme.outlineVariant),
      ),
      child: Material(color: Colors.transparent,
        child: InkWell(
          customBorder: RoundedRectangleBorder(
            borderRadius: radius ?? BorderRadius.circular(18)),
          onTap: onTap,
          child: Padding(padding: padding ?? const EdgeInsets.all(12),
            child: child),
        )),
    );
  }
}
