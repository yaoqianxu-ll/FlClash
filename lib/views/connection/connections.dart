import 'package:fl_clash/common/common.dart'
    hide AppShape, BuildContextExtension, ColorExtension, AppCorner,
        TextStyleExtension;
import 'package:fl_clash/core/controller.dart';
import 'package:fl_clash/core/method.dart';
import 'package:fl_clash/enum/enum.dart' hide ItemPosition;
import 'package:fl_clash/features/features.dart';
import 'package:fl_clash/models/models.dart'
    hide IconButtonData, AppBarSearchState;
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/list_item.dart';
import 'package:fl_clash/ui/null_status_illustration.dart';
import 'package:fl_clash/ui/scaffold/scaffold.dart';
import 'package:fl_clash/widgets/active_polling.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:prism_ui/prism_ui.dart'
    hide AdaptiveSizeExt, BaseNavigator, commonDuration;

class ConnectionsView extends ConsumerStatefulWidget {
  final Future<List<TrackerInfo>> Function()? connectionsReader;
  final TrackerInfoFilter initialFilter;

  const ConnectionsView({
    super.key,
    @visibleForTesting this.connectionsReader,
    this.initialFilter = const TrackerInfoFilter(),
  });

  @override
  ConsumerState<ConnectionsView> createState() => _ConnectionsViewState();
}

class _ConnectionsViewState extends ConsumerState<ConnectionsView>
    with mui.WidgetsBindingObserver, ActivePollingMixin<ConnectionsView> {
  CoreController get _core => ref.read(coreHandlerProvider);

  final _listController = TrackerInfoListController();
  final ScrollController _scrollController = ScrollController();
  late TrackerInfoFilter _trackerFilter = widget.initialFilter;
  late bool _showFilterBar = widget.initialFilter.isNotEmpty;
  TrackerInfoSortType? _sortType;
  bool _sortAscending = false;
  DateTime? _lastUpdatedAt;

  @override
  Duration get pollInterval => const Duration(seconds: 1);

  List<Widget> _buildActions() {
    final appLocalizations = currentAppLocalizations;
    return [
      IconButton(
        tooltip: appLocalizations.filter,
        isSelected: _showFilterBar,
        onPressed: _toggleFilterBar,
        icon: const GlyphIcon(AppGlyphs.filter),
      ),
      IconButton(
        tooltip: appLocalizations.sort,
        onPressed: () async {
          await showNestedSheet(
            context,
            builder: (_) => PrismPageScope(
              child: StatefulBuilder(
                builder: (_, setSheetState) => Scaffold(
                  title: appLocalizations.sort,
                  body: _ConnectionSortView(
                    sortType: _sortType,
                    sortAscending: _sortAscending,
                    onSortChanged: (type, ascending) {
                      setState(() {
                        if (_sortType == type && _sortAscending == ascending) {
                          _sortType = null;
                        } else {
                          _sortType = type;
                          _sortAscending = ascending;
                        }
                      });
                      setSheetState(() {});
                    },
                  ),
                ),
              ),
            ),
          );
          if (!mounted) return;
          await _refreshConnections();
        },
        icon: const GlyphIcon(AppGlyphs.sort),
      ),
    ];
  }

  void _setTrackerFilter(TrackerInfoFilter filter) {
    setState(() {
      _trackerFilter = filter;
      if (filter.isNotEmpty) _showFilterBar = true;
    });
  }

  void _toggleFilterBar() {
    setState(() {
      if (_showFilterBar || _trackerFilter.isNotEmpty) {
        _showFilterBar = false;
        _trackerFilter = const TrackerInfoFilter();
      } else {
        _showFilterBar = true;
      }
    });
  }

  List<TrackerInfo> _sortConnections(List<TrackerInfo> trackerInfos) {
    final sortType = _sortType;
    if (sortType == null) return trackerInfos;
    final sorted = List<TrackerInfo>.of(trackerInfos)
      ..sort((a, b) {
        return switch (sortType) {
          TrackerInfoSortType.start => a.start.compareTo(b.start),
          TrackerInfoSortType.uploadTraffic => a.upload.compareTo(b.upload),
          TrackerInfoSortType.downloadTraffic => a.download.compareTo(
            b.download,
          ),
          TrackerInfoSortType.uploadSpeed => (a.uploadSpeed ?? 0).compareTo(
            b.uploadSpeed ?? 0,
          ),
          TrackerInfoSortType.downloadSpeed => (a.downloadSpeed ?? 0).compareTo(
            b.downloadSpeed ?? 0,
          ),
          TrackerInfoSortType.destination => a.title.compareTo(b.title),
          TrackerInfoSortType.process => a.metadata.process.compareTo(
            b.metadata.process,
          ),
          TrackerInfoSortType.port =>
            (int.tryParse(a.metadata.destinationPort) ?? 0).compareTo(
              int.tryParse(b.metadata.destinationPort) ?? 0,
            ),
          TrackerInfoSortType.network => a.metadata.network.compareTo(
            b.metadata.network,
          ),
          TrackerInfoSortType.rule => getTrackerInfoRuleText(
            a,
          ).compareTo(getTrackerInfoRuleText(b)),
          TrackerInfoSortType.proxyChains =>
            a.chains.join('\n').compareTo(b.chains.join('\n')),
        };
      });
    return _sortAscending ? sorted : sorted.reversed.toList();
  }

  @override
  Future<void> poll(PollGuard isCurrent) async {
    final trackerInfos = await _readConnections();
    if (trackerInfos == null || !isCurrent()) {
      return;
    }
    _applyConnections(trackerInfos);
  }

  Future<void> _refreshConnections() async {
    final trackerInfos = await _readConnections();
    if (trackerInfos == null || !mounted) {
      return;
    }
    _applyConnections(trackerInfos);
  }

  Future<List<TrackerInfo>?> _readConnections() async {
    try {
      final connectionsReader = widget.connectionsReader;
      return connectionsReader != null
          ? await connectionsReader()
          : await _core.getConnections();
    } catch (error) {
      commonPrint.log(
        'updateConnections error: $error',
        logLevel: coreFailureLogLevel(error),
      );
      return null;
    }
  }

  void _applyConnections(List<TrackerInfo> trackerInfos) {
    final updatedAt = DateTime.now();
    final previousUpdatedAt = _lastUpdatedAt;
    final previousTrackerInfos = {
      for (final trackerInfo in _listController.value.trackerInfos)
        trackerInfo.id: trackerInfo,
    };
    final updatedTrackerInfos = previousUpdatedAt == null
        ? trackerInfos
        : trackerInfos.map((trackerInfo) {
            final previous = previousTrackerInfos[trackerInfo.id];
            return previous == null
                ? trackerInfo
                : trackerInfo.withCalculatedSpeed(
                    previous: previous,
                    elapsed: updatedAt.difference(previousUpdatedAt),
                  );
          }).toList();
    _lastUpdatedAt = updatedAt;
    final sorted = List.of(updatedTrackerInfos)
      ..sort((a, b) {
        final traffic = (b.upload + b.download).compareTo(
          a.upload + a.download,
        );
        if (traffic != 0) return traffic;
        final start = b.start.compareTo(a.start);
        return start != 0 ? start : a.id.compareTo(b.id);
      });
    _listController.setTrackerInfos(sorted);
  }

  Future<void> _handleCloseConnection(String id) async {
    await _core.closeConnection(id);
    await _refreshConnections();
  }

  @override
  void dispose() {
    _listController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TrackerInfosState>(
      valueListenable: _listController,
      builder: (context, state, _) {
        final appLocalizations = currentAppLocalizations;
        final connections = _sortConnections(
          state.list.withTrackerFilter(_trackerFilter),
        );
        final body = connections.isEmpty
            ? Expanded(
                child: NullStatus(
                  label: appLocalizations.nullTip(
                    appLocalizations.connections,
                  ),
                  illustration: NullStatusIllustration.connections,
                ),
              )
            // The connection rows are shared widgets still drawn on Material,
            // whose ListTile needs a Material ancestor the prism page has not.
            : Expanded(
                child: mui.Material(
                  type: mui.MaterialType.transparency,
                  child: TrackerInfoAnimatedList(
                    controller: _scrollController,
                    trackerInfos: connections,
                    detailTitle: appLocalizations.details(
                      appLocalizations.connection,
                    ),
                    filter: _trackerFilter,
                    onClickFilter: (type, value) {
                      _setTrackerFilter(_trackerFilter.toggle(type, value));
                    },
                    onDetailClosed: _refreshConnections,
                    trailingBuilder: (trackerInfo) => IconButton(
                      tooltip: appLocalizations.close,
                      icon: const GlyphIcon(AppGlyphs.close),
                      onPressed: () {
                        _handleCloseConnection(trackerInfo.id);
                      },
                    ),
                  ),
                ),
              );
        return PrismPageScope(
          child: Scaffold(
            title: appLocalizations.connections,
            isLoading: false,
            searchState: AppBarSearchState(
              onSearch: (value) => _listController.search(value),
            ),
            actions: _buildActions(),
            primaryAction: state.trackerInfos.isEmpty
                ? null
                : IconButtonData(
                    glyph: AppGlyphs.clearAll,
                    tooltip: appLocalizations.closeAll,
                    onPressed: () async {
                      await _core.closeConnections();
                      await _refreshConnections();
                    },
                  ),
            body: Column(
              children: [
                TrackerInfoFilterBar(
                  visible: _showFilterBar,
                  trackerInfos: state.trackerInfos,
                  filter: _trackerFilter,
                  onChanged: _setTrackerFilter,
                ),
                body,
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ConnectionSortView extends StatelessWidget {
  final TrackerInfoSortType? sortType;
  final bool sortAscending;
  final void Function(TrackerInfoSortType type, bool ascending) onSortChanged;

  const _ConnectionSortView({
    required this.sortType,
    required this.sortAscending,
    required this.onSortChanged,
  });

  String _label(BuildContext context, TrackerInfoSortType type) {
    final l10n = currentAppLocalizations;
    return switch (type) {
      TrackerInfoSortType.start => l10n.time,
      TrackerInfoSortType.uploadTraffic => l10n.uploadTraffic,
      TrackerInfoSortType.downloadTraffic => l10n.downloadTraffic,
      TrackerInfoSortType.uploadSpeed => l10n.uploadSpeed,
      TrackerInfoSortType.downloadSpeed => l10n.downloadSpeed,
      TrackerInfoSortType.destination => l10n.destination,
      TrackerInfoSortType.process => l10n.process,
      TrackerInfoSortType.port => l10n.port,
      TrackerInfoSortType.network => l10n.network,
      TrackerInfoSortType.rule => l10n.rule,
      TrackerInfoSortType.proxyChains => l10n.proxyChains,
    };
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: generateGroup([
        for (final type in TrackerInfoSortType.values)
          ListItem(
            title: Text(_label(context, type)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                for (final ascending in [true, false])
                  IconButton(
                    tooltip: ascending
                        ? currentAppLocalizations.ascending
                        : currentAppLocalizations.descending,
                    isSelected: sortType == type && sortAscending == ascending,
                    onPressed: () => onSortChanged(type, ascending),
                    icon: GlyphIcon(
                      ascending ? AppGlyphs.arrowUp : AppGlyphs.arrowDown,
                    ),
                  ),
              ],
            ),
          ),
      ]),
    );
  }
}
