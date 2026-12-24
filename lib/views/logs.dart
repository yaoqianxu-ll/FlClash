import 'dart:async';

import 'package:fl_clash/common/common.dart'
    hide
        AppShape,
        AppCorner,
        BuildContextExtension,
        ColorExtension,
        NumExt;
import 'package:fl_clash/core/controller.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart'
    hide IconButtonData, AppBarSearchState;
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart'
    hide
        commonDuration,
        NextClampingScrollPhysics,
        FloatingScrollbar,
        ScrollToEndBox,
        PageActivityScope;
import 'package:fl_clash/views/networking/prism_record.dart';
import 'package:fl_clash/widgets/inherited.dart';
import 'package:fl_clash/widgets/scroll.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' as prism;
import 'package:super_sliver_list/super_sliver_list.dart';

class LogListController extends ValueNotifier<LogsState> {
  LogListController() : super(const LogsState());

  void search(String query) {
    value = value.copyWith(query: query);
  }

  void setUseRegex(bool useRegex) {
    value = value.copyWith(useRegex: useRegex);
  }

  void toggleSource(LogSource source) {
    value = value.toggleSource(source);
  }

  void toggleLevel(LogLevel level) {
    value = value.toggleLevel(level);
  }

  void clearFilters() {
    value = value.clearFilters();
  }

  void setLogs(List<Log> logs) {
    if (identical(logs, value.logs)) {
      return;
    }
    value = value.copyWith(
      logs: value.autoScrollToEnd
          ? logs
          : retainTrimmedHead(value.logs, logs, pausedMaxLogsLength),
    );
  }

  void setAutoScrollToEnd(bool autoScrollToEnd) {
    value = value.copyWith(autoScrollToEnd: autoScrollToEnd);
  }

  void resumeAutoScrollToEnd(List<Log> logs) {
    value = value.copyWith(autoScrollToEnd: true, logs: logs);
  }
}

class LogsView extends ConsumerStatefulWidget {
  const LogsView({super.key});

  @override
  ConsumerState<LogsView> createState() => _LogsViewState();
}

class _LogsViewState extends ConsumerState<LogsView> {
  final _listController = LogListController();
  late final ScrollController _scrollController;
  late final CoreController _core;
  bool _logListening = false;
  bool _isPageActive = true;

  @override
  void initState() {
    super.initState();
    _core = ref.read(coreHandlerProvider);
    _scrollController = ScrollController(initialScrollOffset: double.maxFinite);
    _listController.setLogs(ref.read(logsProvider).list);
    ref.listenManual(logsProvider.select((state) => state.revision), (_, _) {
      updateLogsThrottler();
    });
    ref.listenManual(coreStatusProvider, (_, _) => _syncListening());
    globalState.isBackground.addListener(_syncListening);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isPageActive = PageActivityScope.isActiveOf(context);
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
    if (!_isPageActive ||
        globalState.isBackground.value ||
        ref.read(coreStatusProvider) != CoreStatus.connected) {
      _stopListening();
      return;
    }
    _startListening();
  }

  void _startListening() {
    if (_logListening) return;
    _logListening = true;
    unawaited(
      _core.startLogNotify().then((logs) {
        if (!mounted || !_logListening) return;
        ref
            .read(logsProvider.notifier)
            .addLogs(
              logs.map((log) => log.copyWith(source: LogSource.core)).toList(),
            );
      }),
    );
  }

  void _stopListening() {
    if (!_logListening) return;
    _logListening = false;
    _core.stopLogNotify();
  }

  Future<void> _handleExport() async {
    final appLocalizations = currentAppLocalizations;
    final res = await globalState.safeRun<bool>(() async {
      return ref.read(logsProvider.notifier).exportLogs();
    }, title: appLocalizations.exportLogs);
    if (res != true) return;
    unawaited(
      dialogs.showMessage(
        title: appLocalizations.tip,
        message: TextSpan(text: appLocalizations.exportSuccess),
      ),
    );
  }

  void updateLogsThrottler() {
    throttler.call(FunctionTag.logs, () {
      if (!mounted) {
        return;
      }
      _listController.setLogs(ref.read(logsProvider).list);
    }, duration: commonDuration);
  }

  List<PopupMenuItem> _filterMenu(LogsState state) {
    final appLocalizations = currentAppLocalizations;
    return [
      PopupMenuItem(
        glyph: AppGlyphs.dns,
        label: appLocalizations.source,
        subItems: [
          for (final source in LogSource.values)
            PopupMenuItem(
              label: source.name.toUpperCase(),
              checked: state.sources.contains(source),
              keepsOpen: true,
              onPressed: () => _listController.toggleSource(source),
            ),
        ],
      ),
      PopupMenuItem(
        glyph: AppGlyphs.warning,
        label: appLocalizations.level,
        subItems: [
          for (final level in LogLevel.values)
            if (level != LogLevel.silent)
              PopupMenuItem(
                label: level.name.toUpperCase(),
                checked: state.levels.contains(level),
                keepsOpen: true,
                onPressed: () => _listController.toggleLevel(level),
              ),
        ],
      ),
      PopupMenuItem(
        glyph: AppGlyphs.reset,
        label: appLocalizations.reset,
        onPressed: _listController.clearFilters,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = currentAppLocalizations;
    return ValueListenableBuilder<LogsState>(
      valueListenable: _listController,
      builder: (context, state, _) {
        final autoScrollToEnd = state.autoScrollToEnd;
        return PrismPageScope(
          child: prism.PageActivityScope(
            isActive: PageActivityScope.isActiveOf(context),
            child: Scaffold(
            title: appLocalizations.logs,
            searchState: AppBarSearchState(
              onSearch: _listController.search,
            ),
            searchActions: [
              IconButtonData(
                glyph: AppGlyphs.regex,
                tooltip: appLocalizations.regexSearch,
                isSelected: state.useRegex,
                onPressed: () {
                  _listController.setUseRegex(!state.useRegex);
                  setState(() {});
                },
              ),
            ],
            iconActions: [
              IconButtonData(
                glyph: AppGlyphs.filter,
                tooltip: appLocalizations.filter,
                isSelected: state.hasFilters,
                menuItems: () => _filterMenu(state),
                onPressed: null,
              ),
              IconButtonData(
                glyph: AppGlyphs.export,
                tooltip: appLocalizations.exportLogs,
                onPressed: _handleExport,
              ),
              IconButtonData(
                glyph: autoScrollToEnd
                    ? AppGlyphs.playPause(1)
                    : AppGlyphs.playPause(0),
                tooltip: autoScrollToEnd
                    ? appLocalizations.stop
                    : appLocalizations.start,
                isSelected: autoScrollToEnd,
                onPressed: () {
                  if (autoScrollToEnd) {
                    _listController.setAutoScrollToEnd(false);
                  } else {
                    _listController.resumeAutoScrollToEnd(
                      ref.read(logsProvider).list,
                    );
                  }
                },
              ),
            ],
            body: _buildBody(context, state),
          ),
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, LogsState state) {
    final logs = state.list;
    return NullStatusSwitcher(
      isEmpty: logs.isEmpty,
      nullStatus: NullStatus(
        illustration: NullStatusIllustration.logs,
        label: currentAppLocalizations.nullTip(
          currentAppLocalizations.logs,
        ),
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: FloatingScrollbar(
          controller: _scrollController,
          hintBuilder: (fraction) {
            final index = (fraction * (logs.length - 1)).round();
            return logs[index].dateTime;
          },
          child: ScrollToEndBox(
            onCancelToEnd: () {
              _listController.setAutoScrollToEnd(false);
            },
            controller: _scrollController,
            enable: state.autoScrollToEnd,
            dataSource: logs,
            child: SuperListView.separated(
              physics: const NextClampingScrollPhysics(),
              reverse: true,
              shrinkWrap: true,
              controller: _scrollController,
              padding: context.listInsets.page(
                top: context.contentTopPadding,
                bottom: 16 + context.bottomInset,
              ),
              itemCount: logs.length,
              separatorBuilder: (_, _) => const Divider(height: 0),
              itemBuilder: (_, index) {
                final log = logs[index];
                return LogItem(
                  log: log,
                  onToggleSource: _listController.toggleSource,
                  onToggleLevel: _listController.toggleLevel,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class LogItem extends StatelessWidget {
  final Log log;
  final ValueChanged<LogSource>? onToggleSource;
  final ValueChanged<LogLevel>? onToggleLevel;

  const LogItem({
    super.key,
    required this.log,
    this.onToggleSource,
    this.onToggleLevel,
  });

  @override
  Widget build(BuildContext context) {
    final tone = switch (log.logLevel) {
      LogLevel.warning => RecordTone.warning,
      LogLevel.error => RecordTone.error,
      LogLevel.info => RecordTone.neutral,
      LogLevel.debug || LogLevel.silent => RecordTone.muted,
    };
    return PrismRecordRow(
      tone: tone,
      header: PrismRecordHeader(
        children: [
          PrismRecordTime(log.dateTime),
          PrismRecordTag(
            label: log.source.name.toUpperCase(),
            tone: RecordTone.muted,
            onPressed: () => onToggleSource?.call(log.source),
          ),
          PrismRecordTag(
            label: log.logLevel.name.toUpperCase(),
            tone: tone,
            onPressed: () => onToggleLevel?.call(log.logLevel),
          ),
        ],
      ),
      body: SelectableText(
        log.payload,
        style: PrismRecordText.primaryOf(context),
      ),
    );
  }
}
