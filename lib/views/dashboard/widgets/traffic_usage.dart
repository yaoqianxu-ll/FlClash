import 'dart:math';

import 'package:fl_clash/common/common.dart'
    hide AppShape, AppRadius, AppCorner, BuildContextExtension, ColorExtension;
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/donut_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../prism_cards.dart';
import 'dashboard_action_card.dart';
import 'traffic_details.dart';

class TrafficUsage extends StatelessWidget {
  const TrafficUsage({super.key});

  void _showDetails(BuildContext context) {
    showFloatingDialog<void>(context: context, child: const TrafficDetails());
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = currentAppLocalizations;
    final color = context.colorScheme.onSurfaceVariant;
    return SizedBox(
      height: getWidgetHeight(2),
      child: RepaintBoundary(
        child: DashboardActionCard(
          onPressed: () => _showDetails(context),
          onLongPress: () => _showDetails(context),
          leading: GlyphIcon(AppGlyphs.dataUsage, size: 20, color: color),
          title: appLocalizations.trafficUsage,
          actionGlyph: AppGlyphs.info,
          actionTooltip: appLocalizations.details(
            appLocalizations.trafficUsage,
          ),
          onActionPressed: () => _showDetails(context),
          expandChild: true,
          child: Consumer(
            builder: (_, ref, _) {
              final totalTraffic = ref.watch(totalTrafficProvider);
              return _TrafficUsageBody(
                up: totalTraffic.up,
                down: totalTraffic.down,
              );
            },
          ),
        ),
      ),
    );
  }
}

class _TrafficUsageBody extends StatelessWidget {
  const _TrafficUsageBody({required this.up, required this.down});

  final num up;
  final num down;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final upColor = colorScheme.primary;
    final downColor = colorScheme.secondary;
    return Padding(
      padding: const EdgeInsets.only(left: 28),
      child: Column(
        mainAxisSize: MainAxisSize.max,
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            child: _TrafficChart(
              up: up,
              down: down,
              upColor: upColor,
              downColor: downColor,
            ),
          ),
          _TrafficDataItem(
            glyph: AppGlyphs.arrowUp,
            glyphColor: upColor,
            value: up,
          ),
          const SizedBox(height: 8),
          _TrafficDataItem(
            glyph: AppGlyphs.arrowDown,
            glyphColor: downColor,
            value: down,
          ),
        ],
      ),
    );
  }
}

class _TrafficChart extends StatelessWidget {
  const _TrafficChart({
    required this.up,
    required this.down,
    required this.upColor,
    required this.downColor,
  });

  final num up;
  final num down;
  final Color upColor;
  final Color downColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisSize: MainAxisSize.max,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: DonutChart(
              data: [
                DonutChartData(value: up.toDouble(), color: upColor),
                DonutChartData(value: down.toDouble(), color: downColor),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: _TrafficLegend(upColor: upColor, downColor: downColor),
          ),
        ],
      ),
    );
  }
}

class _TrafficLegend extends StatelessWidget {
  const _TrafficLegend({required this.upColor, required this.downColor});

  final Color upColor;
  final Color downColor;

  @override
  Widget build(BuildContext context) {
    final appLocalizations = currentAppLocalizations;
    final labelStyle = dashboardCardNoteOf(context);
    return LayoutBuilder(
      builder: (_, container) {
        final uploadLabel = _label(appLocalizations.upload, labelStyle);
        final downloadLabel = _label(appLocalizations.download, labelStyle);
        final uploadSize = _measureLabel(context, uploadLabel);
        final downloadSize = _measureLabel(context, downloadLabel);
        final maxLabelWidth = max(uploadSize.width, downloadSize.width);
        if (maxLabelWidth + 24 > container.maxWidth ||
            uploadSize.height + downloadSize.height + 4 > container.maxHeight) {
          return const SizedBox.shrink();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _LegendEntry(color: upColor, label: uploadLabel),
            const SizedBox(height: 4),
            _LegendEntry(color: downColor, label: downloadLabel),
          ],
        );
      },
    );
  }

  Size _measureLabel(BuildContext context, Text label) {
    final painter = TextPainter(
      text: TextSpan(text: label.data, style: label.style),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: Directionality.of(context),
      maxLines: 1,
    )..layout();
    final size = painter.size;
    painter.dispose();
    return size;
  }

  Text _label(String text, TextStyle style) {
    return Text(
      maxLines: 1,
      text,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
}

class _LegendEntry extends StatelessWidget {
  const _LegendEntry({required this.color, required this.label});

  final Color color;
  final Text label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 20,
          height: 8,
          decoration: ShapeDecoration(
            color: color,
            shape: AppShape.all(AppCorner.full),
          ),
        ),
        const SizedBox(width: 4),
        label,
      ],
    );
  }
}

class _TrafficDataItem extends StatelessWidget {
  const _TrafficDataItem({
    required this.glyph,
    required this.glyphColor,
    required this.value,
  });

  final Glyph glyph;
  final Color glyphColor;
  final num value;

  @override
  Widget build(BuildContext context) {
    final style = dashboardCardNoteOf(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      mainAxisSize: MainAxisSize.max,
      children: [
        Expanded(
          child: Row(
            children: [
              GlyphIcon(glyph, size: 14, color: glyphColor),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  value.traffic.value,
                  style: style,
                  maxLines: 1,
                ),
              ),
            ],
          ),
        ),
        Text(value.traffic.unit, style: style),
      ],
    );
  }
}
