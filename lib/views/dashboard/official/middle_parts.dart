import 'package:fl_clash/common/common.dart'
    hide AppShape, AppCorner, ColorExtension;
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart'
    show AppShape, AppTextStyle, ButtonStyle, IconButton, TapTargetSize;

import 'layout.dart';
import 'style.dart';

TextStyle middleCardTitle(BuildContext context) =>
    DashboardDensityScope.of(context).isDesktop
    ? DashboardText.cardTitle(context)
    : DashboardText.mobileCardTitle(context);

/// A figure on a middle-row card: tabular, tightened so its line box stands
/// as tall as the digits rather than as tall as the role's leading.
TextStyle middleFigure(
  BuildContext context,
  AppTextStyle style, {
  Color? color,
}) => DashboardText.figure(context, style, color: color).copyWith(height: 1.1);

/// The line every middle-row card opens with: a glyph, its title, its actions.
class MiddleCardHeader extends StatelessWidget {
  const MiddleCardHeader({
    super.key,
    required this.glyph,
    required this.title,
    this.trailing = const [],
  });

  static const double height = 24;

  final Glyph glyph;
  final String title;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Row(
        children: [
          GlyphIcon(
            glyph,
            size: 16,
            color: context.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: middleCardTitle(context),
            ),
          ),
          ...trailing,
        ],
      ),
    );
  }
}

/// A glyph action that stays on the header's own line.
class MiddleCardAction extends StatelessWidget {
  const MiddleCardAction({
    super.key,
    required this.glyph,
    required this.tooltip,
    required this.onPressed,
    this.color,
  });

  static const double size = 24;

  final Glyph glyph;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.colorScheme.onSurfaceVariant;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: GlyphIcon(glyph, size: 16, color: color),
      style: ButtonStyle.from(
        minimumSize: const Size.square(size),
        fixedSize: const Size.square(size),
        padding: EdgeInsets.zero,
        tapTargetSize: TapTargetSize.shrinkWrap,
      ),
    );
  }
}

/// The tone-filled tile a middle-row card sets its secondary lines on.
class MiddleBlock extends StatelessWidget {
  const MiddleBlock({
    super.key,
    this.padding = const EdgeInsets.all(8),
    required this.child,
  });

  final EdgeInsetsGeometry padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: DashboardColors.of(context).tone,
        shape: AppShape.all(DashboardCorner.tab),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}
