import 'package:fl_clash/common/common.dart' hide AppCorner, AppShape;
import 'package:fl_clash/core/controller.dart';
import 'package:fl_clash/core/method.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/widgets/active_polling.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart'
    show AppShape, AppTextStyle, PressSurface, PrismListView;

import 'card_shell.dart';
import 'layout.dart';
import 'style.dart';

const _maxRows = 60;
const _cellInset = 8.0;
const _tabInsetPad = 3.0;
const _tableGap = 12.0;
const _badgeSize = 22.0;
const _badgeCorner = 7.0;
const _builtinExits = {'DIRECT', 'REJECT', 'REJECT-DROP', 'PASS', 'COMPATIBLE'};

/// The feeds the card's pill tabs switch between.
enum _Feed { connections, requests, dns }

double _tabHeightOf(DashboardDensity density) => density.isCompact ? 32 : 36;

double _rowHeightOf(DashboardDensity density) => density.isCompact ? 32 : 34;

String _initialOf(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return '?';
  return String.fromCharCode(trimmed.runes.first).toUpperCase();
}

/// One rendered line of the table, already flattened to what a cell shows.
class _FeedRow {
  const _FeedRow({
    required this.badge,
    required this.source,
    required this.target,
    required this.exit,
    required this.down,
    required this.up,
  });

  final String badge;
  final String source;
  final String target;
  final String exit;
  final String down;
  final String up;
}

/// The live connection, recent request and DNS query lists of the running
/// core, behind one table.
class ConnectionStatsCard extends ConsumerStatefulWidget {
  const ConnectionStatsCard({super.key});

  @override
  ConsumerState<ConnectionStatsCard> createState() =>
      _ConnectionStatsCardState();
}

class _ConnectionStatsCardState extends ConsumerState<ConnectionStatsCard>
    with WidgetsBindingObserver, ActivePollingMixin<ConnectionStatsCard> {
  var _feed = _Feed.connections;
  var _connections = const <TrackerInfo>[];

  CoreController get _core => ref.read(coreHandlerProvider);

  @override
  Duration get pollInterval => const Duration(seconds: 1);

  @override
  Future<void> poll(PollGuard isCurrent) async {
    if (ref.read(coreStatusProvider) != CoreStatus.connected) {
      if (_connections.isNotEmpty) {
        setState(() => _connections = const <TrackerInfo>[]);
      }
      return;
    }
    final connections = await _readConnections();
    if (connections == null || !isCurrent()) {
      return;
    }
    if (_sameConnections(_connections, connections)) {
      return;
    }
    setState(() => _connections = connections);
  }

  Future<List<TrackerInfo>?> _readConnections() async {
    try {
      return await _core.getConnections();
    } catch (error) {
      commonPrint.log(
        'dashboard connections error: $error',
        logLevel: coreFailureLogLevel(error),
      );
      return null;
    }
  }

  bool _sameConnections(List<TrackerInfo> current, List<TrackerInfo> next) {
    if (current.length != next.length) {
      return false;
    }
    for (var index = 0; index < current.length; index++) {
      final a = current[index];
      final b = next[index];
      if (a.id != b.id ||
          a.upload != b.upload ||
          a.download != b.download ||
          a.chains.join() != b.chains.join()) {
        return false;
      }
    }
    return true;
  }

  List<TrackerInfo> _busiest(List<TrackerInfo> connections) {
    final sorted = List<TrackerInfo>.of(connections)
      ..sort((a, b) {
        final traffic = (b.upload + b.download).compareTo(
          a.upload + a.download,
        );
        return traffic != 0 ? traffic : b.start.compareTo(a.start);
      });
    return sorted;
  }

  _FeedRow _trafficRow(TrackerInfo info) {
    final process = info.metadata.process;
    final host = info.title;
    final port = info.metadata.destinationPort;
    return _FeedRow(
      badge: _initialOf(process),
      source: process.isEmpty ? '—' : process,
      target: host.isEmpty
          ? '—'
          : port.isEmpty
          ? host
          : '$host:$port',
      exit: info.chains.isEmpty ? 'DIRECT' : info.chains.first,
      down: dashboardTraffic(info.download),
      up: dashboardTraffic(info.upload),
    );
  }

  _FeedRow _queryRow(DnsQuery query) {
    return _FeedRow(
      badge: _initialOf(query.domain),
      source: query.initiator?.label ?? '—',
      target: query.domain,
      exit: query.type,
      down: '${query.delay} ms',
      up: query.rcode.isEmpty ? '—' : query.rcode,
    );
  }

  List<_FeedRow> _rowsOf(List<TrackerInfo> requests, List<DnsQuery> queries) {
    return switch (_feed) {
      _Feed.connections => [
        for (final info in _busiest(_connections).take(_maxRows))
          _trafficRow(info),
      ],
      _Feed.requests => [
        for (final info in requests.reversed.take(_maxRows)) _trafficRow(info),
      ],
      _Feed.dns => [
        for (final query in queries.reversed.take(_maxRows)) _queryRow(query),
      ],
    };
  }

  List<String> _labelsOf(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    return switch (_feed) {
      _Feed.connections || _Feed.requests => [
        appLocalizations.source,
        appLocalizations.destination,
        '出口',
        appLocalizations.download,
        appLocalizations.upload,
      ],
      _Feed.dns => [
        appLocalizations.source,
        appLocalizations.domain,
        appLocalizations.recordType,
        appLocalizations.delay,
        appLocalizations.responseCode,
      ],
    };
  }

  Widget _tab(
    BuildContext context, {
    required _Feed feed,
    required String label,
    required int count,
    required double height,
  }) {
    final selected = _feed == feed;
    final colorScheme = context.colorScheme;
    final foreground = selected
        ? colorScheme.onPrimary
        : colorScheme.onSurfaceVariant;
    return PressSurface(
      fill: selected ? colorScheme.primary : const Color(0x00000000),
      shape: AppShape.full,
      onPressed: () {
        if (selected) return;
        setState(() => _feed = feed);
      },
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Text(
                dashboardCount(count),
                maxLines: 1,
                style: AppTextStyle.subheadline
                    .of(context, emphasized: true)
                    .copyWith(color: foreground),
              ),
              Text(
                label,
                maxLines: 1,
                style: AppTextStyle.footnote
                    .of(context, emphasized: true)
                    .copyWith(color: foreground),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabs(
    BuildContext context, {
    required double height,
    required int connections,
    required int requests,
    required int queries,
  }) {
    final colors = DashboardColors.of(context);
    final appLocalizations = context.appLocalizations;
    final inner = height - _tabInsetPad * 2;
    return Container(
      height: height,
      padding: const EdgeInsets.all(_tabInsetPad),
      decoration: ShapeDecoration(color: colors.tone, shape: AppShape.full),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 3,
        children: [
          _tab(
            context,
            feed: _Feed.connections,
            label: appLocalizations.connections,
            count: connections,
            height: inner,
          ),
          _tab(
            context,
            feed: _Feed.requests,
            label: appLocalizations.recentRequests,
            count: requests,
            height: inner,
          ),
          _tab(
            context,
            feed: _Feed.dns,
            label: appLocalizations.dnsQueries,
            count: queries,
            height: inner,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final density = DashboardDensityScope.of(context);
    final scale = DashboardDensityScope.scaleOf(context);
    final padding = dashboardCardPadding(density);
    final tabHeight = _tabHeightOf(density) * scale;
    final rowHeight = _rowHeightOf(density) * scale;
    final tabInset = dashboardCardRadius(density) - tabHeight / 2;
    final cellStart = padding.left - _cellInset;
    final tabRoom = tabInset - cellStart < 0 ? 0.0 : tabInset - cellStart;
    final requests = ref.watch(requestsProvider).list;
    final queries = ref.watch(dnsQueriesProvider).list;
    return DashboardCard(
      padding: EdgeInsets.fromLTRB(cellStart, tabInset, cellStart, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: tabHeight,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: tabRoom),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _tabs(
                    context,
                    height: tabHeight,
                    connections: _connections.length,
                    requests: requests.length,
                    queries: queries.length,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: _tableGap),
          Expanded(
            child: _StatsTable(
              labels: _labelsOf(context),
              rows: _rowsOf(requests, queries),
              rowHeight: rowHeight,
              headerHeight:
                  (DashboardDensityScope.of(context).isCompact ? 28.0 : 32.0) *
                  scale,
            ),
          ),
        ],
      ),
    );
  }
}

/// Column widths shared by the header and every row.
class _TableMetrics {
  const _TableMetrics({
    required this.source,
    required this.exit,
    required this.number,
  });

  factory _TableMetrics.of(double width) => _TableMetrics(
    source: (width * 0.28).clamp(56.0, 124.0).toDouble(),
    exit: (width * 0.22).clamp(42.0, 100.0).toDouble(),
    number: (width * 0.14).clamp(34.0, 62.0).toDouble(),
  );

  final double source;
  final double exit;
  final double number;
}

class _StatsTable extends StatelessWidget {
  const _StatsTable({
    required this.labels,
    required this.rows,
    required this.rowHeight,
    required this.headerHeight,
  });

  final List<String> labels;
  final List<_FeedRow> rows;
  final double rowHeight;
  final double headerHeight;

  @override
  Widget build(BuildContext context) {
    final colors = DashboardColors.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final metrics = _TableMetrics.of(constraints.maxWidth);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(context, colors, metrics),
            Expanded(
              child: ClipRect(
                child: rows.isEmpty
                    ? Padding(
                        padding: EdgeInsets.only(top: rowHeight),
                        child: Center(
                          child: Text(
                            context.appLocalizations.noData,
                            maxLines: 1,
                            style: DashboardText.label(context),
                          ),
                        ),
                      )
                    : PrismListView(
                        padding: const EdgeInsets.only(top: 2),
                        itemExtent: rowHeight,
                        itemCount: rows.length,
                        itemBuilder: (_, index) =>
                            _row(context, colors, metrics, rows[index]),
                      ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _header(
    BuildContext context,
    DashboardColors colors,
    _TableMetrics metrics,
  ) {
    final style = AppTextStyle.caption1
        .of(context, emphasized: true)
        .copyWith(color: context.colorScheme.onSurfaceVariant);
    Widget cell(String label, TextAlign align) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: _cellInset),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: align,
        style: style,
      ),
    );
    return Container(
      height: headerHeight,
      decoration: ShapeDecoration(
        color: colors.tone,
        shape: AppShape.all(DashboardCorner.tableHeader),
      ),
      child: Row(
        children: [
          SizedBox(
            width: metrics.source,
            child: cell(labels[0], TextAlign.start),
          ),
          Expanded(child: cell(labels[1], TextAlign.start)),
          SizedBox(
            width: metrics.exit,
            child: cell(labels[2], TextAlign.start),
          ),
          SizedBox(
            width: metrics.number,
            child: cell(labels[3], TextAlign.end),
          ),
          SizedBox(
            width: metrics.number,
            child: cell(labels[4], TextAlign.end),
          ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    DashboardColors colors,
    _TableMetrics metrics,
    _FeedRow row,
  ) {
    final colorScheme = context.colorScheme;
    final muted = colorScheme.onSurfaceVariant;
    final style = AppTextStyle.footnote.of(context);
    final sourceStyle = AppTextStyle.footnote.of(context, emphasized: true);
    final numberStyle = style.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    // A figure that outgrows its column shrinks instead of losing its unit.
    Widget number(String value) => SizedBox(
      width: metrics.number,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _cellInset),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerEnd,
          child: Text(value, maxLines: 1, style: numberStyle),
        ),
      ),
    );
    return Row(
      children: [
        SizedBox(
          width: metrics.source,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: _cellInset),
            child: Row(
              spacing: 8,
              children: [
                Container(
                  width: _badgeSize,
                  height: _badgeSize,
                  decoration: ShapeDecoration(
                    color: colors.tone2,
                    shape: AppShape.all(_badgeCorner),
                  ),
                  child: Center(
                    child: Text(
                      row.badge,
                      maxLines: 1,
                      style: AppTextStyle.caption2
                          .of(context, emphasized: true)
                          .copyWith(color: muted),
                    ),
                  ),
                ),
                Flexible(
                  child: Text(
                    row.source,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: sourceStyle,
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: _cellInset),
            child: Text(
              row.target,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
        ),
        SizedBox(
          width: metrics.exit,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: _cellInset),
            child: Text(
              row.exit,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style.copyWith(
                color: _builtinExits.contains(row.exit) ? muted : null,
              ),
            ),
          ),
        ),
        number(row.down),
        number(row.up),
      ],
    );
  }
}
