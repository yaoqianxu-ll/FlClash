import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart'
    show AppShape, PressSurface, SurfaceLevel;

import 'layout.dart';
import 'style.dart';

/// The card surface every official dashboard tile sits on.
///
/// Taken from official 0.9.7 `views/dashboard/widgets/card.dart`: a large
/// rounded superellipse filled with [SurfaceLevel.card], the desktop radius
/// (32) / mobile radius (34), and the design's insets.
class DashboardCard extends StatelessWidget {
  const DashboardCard({
    super.key,
    this.padding,
    this.onTap,
    this.side = BorderSide.none,
    this.radius,
    this.color,
    required this.child,
  });

  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final BorderSide side;
  final double? radius;
  final Color? color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final density = DashboardDensityScope.of(context);
    final shape = AppShape.all(radius ?? dashboardCardRadius(density));
    final fill = color ?? DashboardColors.of(context).card;
    final content = Padding(
      padding: padding ?? dashboardCardPadding(density),
      child: child,
    );
    if (onTap != null) {
      return PressSurface(
        fill: fill,
        shape: shape,
        onPressed: onTap,
        childFills: true,
        child: content,
      );
    }
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: fill,
        shape: side == BorderSide.none ? shape : shape.copyWith(side: side),
      ),
      child: content,
    );
  }
}

EdgeInsets dashboardCardPadding(DashboardDensity density) =>
    switch (density) {
      DashboardDensity.standard => LargeCardInsets.wide,
      DashboardDensity.compact => const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 16,
      ),
      DashboardDensity.mobile => LargeCardInsets.narrow,
    };

double dashboardCardRadius(DashboardDensity density) => density.isDesktop
    ? DashboardCorner.desktopCard
    : DashboardCorner.mobileCard;
