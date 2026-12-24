import 'package:fl_clash/common/common.dart'
    hide AppShape, AppRadius, AppCorner, BuildContextExtension, ColorExtension;
import 'package:fl_clash/core/method.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/core.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/active_polling.dart';
import 'package:fl_clash/widgets/donut_chart.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' hide commonDuration;

import '../prism_cards.dart';

enum _TrafficDirection {
  both,
  upload,
  download;

  int value(NodeTraffic node) => switch (this) {
    both => node.up + node.down,
    upload => node.up,
    download => node.down,
  };

  Glyph get glyph => switch (this) {
    both => AppGlyphs.swap,
    upload => AppGlyphs.arrowUp,
    download => AppGlyphs.arrowDown,
  };
}

typedef _TrafficSlice = ({NodeTraffic? node, int value, Color color});

class TrafficDetails extends ConsumerStatefulWidget {
  const TrafficDetails({super.key});

  @override
  ConsumerState<TrafficDetails> createState() => _TrafficDetailsState();
}

class _TrafficDetailsState extends ConsumerState<TrafficDetails>
    with WidgetsBindingObserver, ActivePollingMixin<TrafficDetails> {
  final _colorSlots = List<(String, String)?>.filled(6, null);
  bool _showDirect = true;
  _TrafficDirection _direction = _TrafficDirection.both;
  AsyncSnapshot<List<NodeTraffic>> _snapshot = const AsyncSnapshot.waiting();

  @override
  Duration get pollInterval => const Duration(seconds: 2);

  @override
  Future<void> poll(PollGuard isCurrent) async {
    try {
      final nodes = await ref.read(coreHandlerProvider).getNodeTraffic();
      if (isCurrent()) {
        setState(() {
          _snapshot = AsyncSnapshot.withData(ConnectionState.done, nodes);
        });
      }
    } catch (error, stackTrace) {
      commonPrint.log(
        'getNodeTraffic error: $error',
        logLevel: coreFailureLogLevel(error),
      );
      if (isCurrent()) {
        setState(() {
          _snapshot = AsyncSnapshot.withError(
            ConnectionState.done,
            error,
            stackTrace,
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = currentAppLocalizations;
    return AlertDialog(
      title: l10n.nodeTrafficUsage,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.confirm),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedControl<_TrafficDirection>(
            segments: [
              for (final direction in _TrafficDirection.values)
                (direction, _labelOf(l10n, direction)),
            ],
            value: _direction,
            onChanged: (value) => setState(() => _direction = value),
          ),
          if (_snapshot.data case final nodes?)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final direction in _TrafficDirection.values)
                      _DirectionFigure(
                        direction: direction,
                        total: nodes
                            .where(
                              (node) => _showDirect || node.name != 'DIRECT',
                            )
                            .fold(0, (sum, node) => sum + direction.value(node)),
                        selected: direction == _direction,
                      ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          if (_snapshot.hasError)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(l10n.nodeTrafficReadFailed),
            )
          else if (!_snapshot.hasData)
            const SizedBox(
              height: 80,
              child: Center(child: ActivityIndicator()),
            )
          else
            _buildBreakdown(context, _snapshot.requireData),
        ],
      ),
    );
  }

  String _labelOf(AppLocalizations l10n, _TrafficDirection direction) =>
      switch (direction) {
        _TrafficDirection.both => l10n.trafficBoth,
        _TrafficDirection.upload => l10n.upload,
        _TrafficDirection.download => l10n.download,
      };

  Widget _buildBreakdown(BuildContext context, List<NodeTraffic> nodes) {
    final l10n = currentAppLocalizations;
    final total = nodes.fold(0, (sum, node) => sum + _direction.value(node));
    final direct = nodes.where((node) => node.name == 'DIRECT').firstOrNull;
    final directValue = direct == null ? 0 : _direction.value(direct);
    final proxyTotal = total - directValue;
    final chartTotal = _showDirect ? total : proxyTotal;
    final colors = context.colorScheme;
    final palette = [
      colors.primary,
      colors.secondary,
      colors.tertiary,
      colors.primaryContainer,
      colors.secondaryContainer,
      colors.tertiaryContainer,
    ];
    final ordered = nodes.where((node) => node.name != 'DIRECT').toList()
      ..sort((a, b) {
        final value = _direction.value(b).compareTo(_direction.value(a));
        if (value != 0) return value;
        final provider = a.provider.compareTo(b.provider);
        return provider != 0 ? provider : a.name.compareTo(b.name);
      });
    final selectedById = {
      for (final node
          in ordered
              .where((node) => _direction.value(node) * 20 > chartTotal)
              .take(palette.length))
        (node.provider, node.name): node,
    };
    final otherNodes = ordered
        .where(
          (node) =>
              _direction.value(node) > 0 &&
              !selectedById.containsKey((node.provider, node.name)),
        )
        .toList();
    if (otherNodes.length == 1 && selectedById.length < palette.length) {
      final node = otherNodes.single;
      selectedById[(node.provider, node.name)] = node;
    }
    for (var index = 0; index < _colorSlots.length; index++) {
      if (!selectedById.containsKey(_colorSlots[index])) {
        _colorSlots[index] = null;
      }
    }
    for (final id in selectedById.keys) {
      if (!_colorSlots.contains(id)) {
        _colorSlots[_colorSlots.indexOf(null)] = id;
      }
    }
    final slices = <_TrafficSlice>[];
    for (var index = 0; index < palette.length; index++) {
      final node = selectedById[_colorSlots[index]];
      slices.add((
        node: node,
        value: node == null ? 0 : _direction.value(node),
        color: palette[index],
      ));
    }
    slices.addAll([
      (
        node: null,
        value:
            proxyTotal -
            selectedById.values.fold(
              0,
              (sum, node) => sum + _direction.value(node),
            ),
        color: colors.outline,
      ),
      (
        node: direct ?? const NodeTraffic(name: 'DIRECT'),
        value: directValue,
        color: colors.onSurfaceVariant.withValues(alpha: 0.38),
      ),
    ]);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: SizedBox.square(
            dimension: 150,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: DonutChart(
                    gapScale: 1.4,
                    data: [
                      for (final slice in slices)
                        DonutChartData.exact(
                          value: slice.node?.name == 'DIRECT' && !_showDirect
                              ? 0
                              : slice.value.toDouble(),
                          dashed: slice.node?.name == 'DIRECT',
                          color: slice.color,
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        switch (_direction) {
                          _TrafficDirection.both => l10n.totalTraffic,
                          _TrafficDirection.upload => l10n.uploadTraffic,
                          _TrafficDirection.download => l10n.downloadTraffic,
                        },
                        style: dashboardCardNoteOf(context),
                        textAlign: TextAlign.center,
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _formatTraffic(chartTotal),
                          style: AppTextStyle.title3.of(
                            context,
                            emphasized: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (total == 0) Text(l10n.noData),
        for (final slice in slices.where((slice) => slice.value > 0))
          _buildLegendRow(context, slice, chartTotal),
      ],
    );
  }

  Widget _buildLegendRow(
    BuildContext context,
    _TrafficSlice slice,
    int chartTotal,
  ) {
    final l10n = currentAppLocalizations;
    final colors = context.colorScheme;
    final isDirect = slice.node?.name == 'DIRECT';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final textScaler = MediaQuery.textScalerOf(context);
          final horizontal = constraints.maxWidth >= textScaler.scale(280);
          final wideSpacing = constraints.maxWidth >= textScaler.scale(240);
          return Row(
            children: [
              SizedBox(
                width: 20,
                child: isDirect
                    ? Row(
                        children: [
                          for (var i = 0; i < 3; i++) ...[
                            Container(
                              width: 4,
                              height: 4,
                              decoration: ShapeDecoration(
                                color: slice.color,
                                shape: AppShape.all(AppCorner.full),
                              ),
                            ),
                            if (i < 2) const SizedBox(width: 3),
                          ],
                        ],
                      )
                    : Container(
                        height: 8,
                        decoration: ShapeDecoration(
                          color: slice.color,
                          shape: AppShape.all(AppCorner.full),
                        ),
                      ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: TooltipText(
                            text: Text(
                              isDirect
                                  ? l10n.direct
                                  : slice.node?.name ?? l10n.other,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyle.subheadline.of(context),
                            ),
                          ),
                        ),
                        if (isDirect)
                          IconButton(
                            tooltip: _showDirect ? l10n.hide : l10n.show,
                            onPressed: () =>
                                setState(() => _showDirect = !_showDirect),
                            icon: GlyphIcon(
                              _showDirect ? AppGlyphs.eye : AppGlyphs.eyeOff,
                              size: 18,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                    if (slice.node?.provider.isNotEmpty ?? false)
                      Text(
                        slice.node!.provider,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: dashboardCardNoteOf(context),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flex(
                direction: horizontal ? Axis.horizontal : Axis.vertical,
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _formatTraffic(slice.value),
                    style: dashboardCardNoteOf(context),
                  ),
                  if (!isDirect || _showDirect) ...[
                    SizedBox(
                      width: wideSpacing ? 6 : 0,
                      height: wideSpacing ? 0 : 2,
                    ),
                    Text(
                      '${(chartTotal == 0 ? 0 : slice.value / chartTotal * 100).toStringAsFixed(1)}%',
                      style: dashboardCardNoteOf(context),
                    ),
                  ],
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DirectionFigure extends StatelessWidget {
  const _DirectionFigure({
    required this.direction,
    required this.total,
    required this.selected,
  });

  final _TrafficDirection direction;
  final int total;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? context.colorScheme.primary
        : context.colorScheme.onSurfaceVariant;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlyphIcon(direction.glyph, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            _formatTraffic(total),
            style: dashboardCardNoteOf(context).copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

String _formatTraffic(int value) {
  final traffic = value.traffic;
  return '${traffic.value} ${traffic.unit}';
}
