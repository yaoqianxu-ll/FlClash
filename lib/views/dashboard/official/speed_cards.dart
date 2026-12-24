import 'dart:math' as math;

import 'package:fl_clash/common/common.dart'
    hide AppShape, AppRadius, AppCorner, BuildContextExtension, ColorExtension;
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' hide commonDuration;

import 'card_shell.dart';
import 'layout.dart';
import 'style.dart';

/// The least value the top of a speed chart stands for, so idle noise stays
/// near the baseline.
const _minSpeedScale = 8 * 1024.0;

enum TrafficDirection {
  upload,
  download;

  num of(Traffic traffic) => this == upload ? traffic.up : traffic.down;

  Glyph get glyph => this == upload ? AppGlyphs.arrowUp : AppGlyphs.arrowDown;

  Color colorOf(BuildContext context) => this == upload
      ? DashboardColors.of(context).series2
      : context.colorScheme.primary;

  Color glyphColorOf(BuildContext context) => this == upload
      ? context.colorScheme.onSurfaceVariant
      : context.colorScheme.primary;

  String labelOf(BuildContext context) => this == upload
      ? currentAppLocalizations.upload
      : currentAppLocalizations.download;
}

class _SpeedChart extends StatelessWidget {
  const _SpeedChart({required this.direction, required this.traffics});

  final TrafficDirection direction;
  final FixedList<Traffic> traffics;

  @override
  Widget build(BuildContext context) {
    return LineChart.monotone(
      key: ValueKey(direction),
      values: [
        for (final traffic in traffics.list) direction.of(traffic).toDouble(),
      ],
      revision: traffics.revision,
      capacity: traffics.maxLength,
      minScale: _minSpeedScale,
      color: direction.colorOf(context),
    );
  }
}

/// Keeps the chart inside the card's corner, which it bleeds up to.
class _CardClipper extends CustomClipper<Path> {
  const _CardClipper(this.radius);

  final double radius;

  @override
  Path getClip(Size size) =>
      AppShape.all(radius).getOuterPath(Offset.zero & size);

  @override
  bool shouldReclip(_CardClipper oldClipper) => oldClipper.radius != radius;
}

/// The upload or the download on its own desktop card.
class SpeedCard extends ConsumerWidget {
  const SpeedCard({super.key, required this.direction});

  final TrafficDirection direction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final density = DashboardDensityScope.of(context);
    final compact = density.isCompact;
    final padding = dashboardCardPadding(density);
    final traffics = ref.watch(trafficsProvider);
    final total = ref.watch(
      totalTrafficProvider.select((state) => direction.of(state)),
    );
    final current = direction.of(traffics.list.safeLast(const Traffic()));
    final peak = traffics.list.fold<num>(
      0,
      (peak, traffic) => math.max(peak, direction.of(traffic)),
    );
    final show = current.traffic;
    return DashboardCard(
      padding: EdgeInsets.zero,
      child: ClipPath(
        clipper: _CardClipper(dashboardCardRadius(density)),
        child: Stack(
          children: [
            Positioned(
              left: -3,
              right: -3,
              bottom: -3,
              height: compact ? 62 : 88,
              child: _SpeedChart(direction: direction, traffics: traffics),
            ),
            Padding(
              padding: padding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 24,
                    child: Row(
                      spacing: 8,
                      children: [
                        GlyphIcon(
                          direction.glyph,
                          size: 18,
                          color: direction.glyphColorOf(context),
                        ),
                        Flexible(
                          child: Text(
                            direction.labelOf(context),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DashboardText.cardTitle(context),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            '峰值 ${dashboardTraffic(peak)}/s',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                            style: DashboardText.label(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: compact ? 6 : 10),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: show.value,
                          style: DashboardText.figure(
                            context,
                            compact
                                ? AppTextStyle.largeTitle
                                : AppTextStyle.display,
                          ),
                        ),
                        TextSpan(
                          text: ' ${show.unit}/s',
                          style: DashboardText.unit(context),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '累计 ${dashboardTraffic(total)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DashboardText.label(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
