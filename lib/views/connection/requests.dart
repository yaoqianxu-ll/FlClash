import 'dart:async';

import 'package:fl_clash/common/common.dart'
    hide AppShape, BuildContextExtension, ColorExtension, AppCorner,
        TextStyleExtension;
import 'package:fl_clash/core/controller.dart';
import 'package:fl_clash/enum/enum.dart' hide ItemPosition;
import 'package:fl_clash/features/features.dart';
import 'package:fl_clash/models/models.dart'
    hide IconButtonData, AppBarSearchState;
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/null_status_illustration.dart';
import 'package:fl_clash/ui/scaffold/scaffold.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Material, MaterialType;
import 'package:prism_ui/prism_ui.dart'
    hide AdaptiveSizeExt, BaseNavigator, NextClampingScrollPhysics,
        commonDuration;

class RequestsView extends ConsumerStatefulWidget {
  final TrackerInfoFilter initialFilter;

  const RequestsView({
    super.key,
    this.initialFilter = const TrackerInfoFilter(),
  });

  @override
  ConsumerState<RequestsView> createState() => _RequestsViewState();
}

class _RequestsViewState extends ConsumerState<RequestsView> {
  final _listController = TrackerInfoListController();
  late final ScrollController _scrollController;
  late final CoreController _core;
  late TrackerInfoFilter _trackerFilter = widget.initialFilter;
  late bool _showFilterBar = widget.initialFilter.isNotEmpty;
  bool _requestListening = false;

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

  @override
  void initState() {
    super.initState();
    _core = ref.read(coreHandlerProvider);
    _scrollController = ScrollController(initialScrollOffset: double.maxFinite);
    _listController.setTrackerInfos(ref.read(requestsProvider).list);
    ref.listenManual(requestsProvider.select((state) => state.revision), (
      _,
      _,
    ) {
      updateRequestsThrottler();
    });
    ref.listenManual(coreStatusProvider, (_, _) => _syncListening());
    globalState.isBackground.addListener(_syncListening);
    _syncListening();
  }

  @override
  void dispose() {
    globalState.isBackground.removeListener(_syncListening);
    _stopListening();
    _listController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _syncListening() {
    if (globalState.isBackground.value ||
        ref.read(coreStatusProvider) != CoreStatus.connected) {
      _stopListening();
      return;
    }
    _startListening();
  }

  void _startListening() {
    if (_requestListening) return;
    _requestListening = true;
    unawaited(
      _core.startRequestNotify().then((requests) {
        if (!mounted || !_requestListening) return;
        ref.read(requestsProvider.notifier).addRequests(requests);
      }),
    );
  }

  void _stopListening() {
    if (!_requestListening) return;
    _requestListening = false;
    _core.stopRequestNotify();
  }

  void updateRequestsThrottler() {
    throttler.call(FunctionTag.requests, () {
      if (!mounted) {
        return;
      }
      _listController.setTrackerInfos(ref.read(requestsProvider).list);
    }, duration: commonDuration);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: _listController,
      builder: (context, state, _) {
        final appLocalizations = currentAppLocalizations;
        final requests = state.list.withTrackerFilter(_trackerFilter);
        final autoScrollToEnd = state.autoScrollToEnd;
        return PrismPageScope(
          child: Scaffold(
            title: appLocalizations.recentRequests,
            searchState: AppBarSearchState(
              onSearch: (value) => _listController.search(value),
            ),
            actions: [
              IconButton(
                tooltip: appLocalizations.filter,
                isSelected: _showFilterBar,
                onPressed: _toggleFilterBar,
                icon: const GlyphIcon(AppGlyphs.filter),
              ),
            ],
            primaryAction: IconButtonData(
              glyph: AppGlyphs.toggle,
              selectedGlyph: AppGlyphs.toggleOn,
              isSelected: autoScrollToEnd,
              tooltip: autoScrollToEnd
                  ? appLocalizations.stop
                  : appLocalizations.start,
              onPressed: () {
                if (autoScrollToEnd) {
                  _listController.setAutoScrollToEnd(false);
                } else {
                  _listController.resumeAutoScrollToEnd(
                    ref.read(requestsProvider).list,
                  );
                }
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
                Expanded(
                  child: NullStatusSwitcher(
                    isEmpty: requests.isEmpty,
                    nullStatus: NullStatus(
                      label: appLocalizations.nullTip(
                        appLocalizations.recentRequests,
                      ),
                      illustration: NullStatusIllustration.requests,
                    ),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: FloatingScrollbar(
                        controller: _scrollController,
                        hintBuilder: (fraction) {
                          final index = (fraction * (requests.length - 1))
                              .round();
                          return requests[index].start.toLocal().showFull;
                        },
                        child: ScrollToEndBox(
                          controller: _scrollController,
                          enable: state.autoScrollToEnd,
                          onCancelToEnd: () {
                            _listController.setAutoScrollToEnd(false);
                          },
                          // The request rows are shared widgets still drawn on
                          // Material, whose ListTile needs a Material ancestor
                          // the prism page has not.
                          child: Material(
                            type: MaterialType.transparency,
                            child: TrackerInfoList(
                              reverse: true,
                              shrinkWrap: true,
                              physics: const NextClampingScrollPhysics(),
                              controller: _scrollController,
                              padding: EdgeInsets.only(
                                bottom: 16 + context.bottomInset,
                              ),
                              trackerInfos: requests,
                              detailTitle: appLocalizations.details(
                                appLocalizations.request,
                              ),
                              filter: _trackerFilter,
                              onClickFilter: (type, value) {
                                _setTrackerFilter(
                                  _trackerFilter.toggle(type, value),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
