import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

/// Shared interactive card built on Asodya v3 Fluent 2 + IBM Carbon tokens:
/// crisp neutral surface (`surfaceL1` -> `surfaceL2` hover), `8px` corners
/// (or strict `0px` corners on any [accentEdge] per `AS3.RULE.02`), and zero
/// glassmorphism blur clutter.
class PremiumHoverCard extends StatefulWidget {
  const PremiumHoverCard({
    super.key,
    required this.child,
    this.accentColor,
    this.accentEdge,
    this.onTap,
    this.padding = const EdgeInsets.all(20),
    this.borderRadius = AsodyaRadius.card,
    this.width = double.infinity,
    this.selected = false,
  });

  final Widget child;
  final Color? accentColor;
  final AsodyaAccentEdge? accentEdge;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double? width;
  final bool selected;

  @override
  State<PremiumHoverCard> createState() => _PremiumHoverCardState();
}

class _PremiumHoverCardState extends State<PremiumHoverCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final ext = AsodyaThemeExtension.of(context);
    final colors = ext.colors;
    final accent = widget.accentColor ?? colors.brandPurple;
    final active = _hovered || widget.selected;
    final effectiveEdge =
        widget.accentEdge ?? (widget.selected ? AsodyaAccentEdge.left : null);
    final resolvedRadius = AsodyaRadius.forAccentEdge(
      effectiveEdge,
      baseRadius: widget.borderRadius.clamp(0.0, AsodyaRadius.modal),
    );

    final inner = Padding(
      padding: widget.padding,
      child: widget.child,
    );

    final surface = AnimatedContainer(
      duration: ext.motion.effectiveFast,
      curve: ext.motion.standardCurve,
      width: widget.width,
      decoration: BoxDecoration(
        color: active ? colors.surfaceL2 : colors.surfaceL1,
        borderRadius: resolvedRadius,
        border: Border.all(
          color: active ? accent : colors.border,
          width: widget.selected ? 1.5 : 1.0,
        ),
      ),
      child: ClipRRect(
        borderRadius: resolvedRadius,
        child: effectiveEdge == null
            ? inner
            : Stack(
                children: [
                  inner,
                  _stripe(effectiveEdge, accent),
                ],
              ),
      ),
    );

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: widget.onTap == null
          ? MouseCursor.defer
          : SystemMouseCursors.click,
      child: widget.onTap == null
          ? surface
          : Material(
              color: Colors.transparent,
              borderRadius: resolvedRadius,
              child: InkWell(
                borderRadius: resolvedRadius,
                onTap: widget.onTap,
                child: surface,
              ),
            ),
    );
  }

  Widget _stripe(AsodyaAccentEdge edge, Color color) => switch (edge) {
    AsodyaAccentEdge.left => Positioned(
      top: 0,
      bottom: 0,
      left: 0,
      width: AsodyaRadius.accentStripeThickness,
      child: ColoredBox(color: color),
    ),
    AsodyaAccentEdge.right => Positioned(
      top: 0,
      bottom: 0,
      right: 0,
      width: AsodyaRadius.accentStripeThickness,
      child: ColoredBox(color: color),
    ),
    AsodyaAccentEdge.top => Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: AsodyaRadius.accentStripeThickness,
      child: ColoredBox(color: color),
    ),
    AsodyaAccentEdge.bottom => Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      height: AsodyaRadius.accentStripeThickness,
      child: ColoredBox(color: color),
    ),
  };
}
