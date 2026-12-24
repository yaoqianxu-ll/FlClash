import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:fl_clash/common/common.dart'
    hide AppShape, AppCorner, ColorExtension;
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/active_polling.dart';
import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart'
    show
        AlertDialog,
        AppShape,
        AppTextStyle,
        ProportionBar,
        TextButton,
        showFloatingDialog;

import 'card_shell.dart';
import 'layout.dart';
import 'middle_parts.dart';
import 'style.dart';

/// The dashboard's 内存信息 card: the app's memory with the core's share of
/// it, read from the same core call the details sheet breaks down.
class MemoryInfoCard extends ConsumerStatefulWidget {
  const MemoryInfoCard({super.key});

  @override
  ConsumerState<MemoryInfoCard> createState() => _MemoryInfoCardState();
}

class _MemoryInfoCardState extends ConsumerState<MemoryInfoCard>
    with WidgetsBindingObserver, ActivePollingMixin<MemoryInfoCard> {
  static const _pollInterval = Duration(seconds: 2);

  final _reading = ValueNotifier(const _Reading());

  @override
  Duration get pollInterval => _pollInterval;

  @override
  Future<void> poll(PollGuard isCurrent) async {
    if (ref.read(coreStatusProvider) != CoreStatus.connected) {
      if (_reading.value.memory != null || _reading.value.failed) {
        _reading.value = const _Reading();
      }
      return;
    }
    try {
      final memory = await ref.read(coreHandlerProvider).getMemory();
      if (!isCurrent() || !mounted) {
        return;
      }
      _reading.value = _Reading(memory: memory);
    } catch (error) {
      commonPrint.log('updateMemory error: $error');
      if (!isCurrent() || !mounted) {
        return;
      }
      _reading.value = _Reading(memory: _reading.value.memory, failed: true);
    }
  }

  @override
  void dispose() {
    _reading.dispose();
    super.dispose();
  }

  void _showDetails() {
    unawaited(
      showFloatingDialog<void>(
        context: context,
        child: _MemoryDetails(
          reading: _reading,
          onClear: () => ref.read(coreHandlerProvider).requestGc(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = currentAppLocalizations;
    final mobile = !DashboardDensityScope.of(context).isDesktop;
    final summary = ValueListenableBuilder(
      valueListenable: _reading,
      builder: (context, reading, _) =>
          _MemorySummary(split: _splitOf(reading.memory), mobile: mobile),
    );
    return DashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: mobile ? MainAxisSize.min : MainAxisSize.max,
        children: [
          MiddleCardHeader(
            glyph: AppGlyphs.memory,
            title: appLocalizations.memoryInfo,
            trailing: [
              MiddleCardAction(
                glyph: AppGlyphs.chevronForward,
                tooltip: appLocalizations.memoryInfo,
                onPressed: _showDetails,
              ),
            ],
          ),
          SizedBox(height: mobile ? 12 : 6),
          if (mobile) summary else Expanded(child: summary),
        ],
      ),
    );
  }
}

class _Reading {
  const _Reading({this.memory, this.failed = false});

  final CoreMemoryInfo? memory;
  final bool failed;
}

/// The app's resident memory split into the core's part and the rest.
///
/// The core runs in its own process on iOS and reports a footprint there, so
/// its memory is counted beside the app's; everywhere else it shares this
/// process and only contributes its own heap.
typedef _Split = ({int app, int? core, int total});

_Split _splitOf(CoreMemoryInfo? memory) {
  final rss = ProcessInfo.currentRss;
  if (memory == null) {
    return (app: rss, core: null, total: rss);
  }
  final separate = memory.footprint > 0;
  final core = separate ? memory.footprint : memory.total;
  if (core <= 0) {
    return (app: rss, core: null, total: rss);
  }
  final app = separate ? rss : math.max(0, rss - core);
  return (app: app, core: core, total: app + core);
}

class _MemorySummary extends StatelessWidget {
  const _MemorySummary({required this.split, required this.mobile});

  final _Split split;
  final bool mobile;

  @override
  Widget build(BuildContext context) {
    final colors = DashboardColors.of(context);
    final total = split.total.traffic;
    final core = split.core;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: mobile ? MainAxisSize.min : MainAxisSize.max,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: total.value,
                style: middleFigure(
                  context,
                  mobile ? AppTextStyle.title1 : AppTextStyle.title2,
                ),
              ),
              TextSpan(
                text: ' ${total.unit}',
                style: DashboardText.unit(context, AppTextStyle.footnote),
              ),
            ],
          ),
          maxLines: 1,
        ),
        if (mobile) const SizedBox(height: 10) else const Spacer(),
        ProportionBar(
          segments: [
            (value: split.app, color: context.colorScheme.primary),
            if (core != null) (value: core, color: colors.series2),
          ],
        ),
        const SizedBox(height: 6),
        _Legend(
          color: context.colorScheme.primary,
          label: currentAppLocalizations.app,
          value: dashboardTraffic(split.app),
        ),
        const SizedBox(height: 2),
        _Legend(
          color: colors.series2,
          label: currentAppLocalizations.core,
          value: core == null ? '—' : dashboardTraffic(core),
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({
    required this.color,
    required this.label,
    required this.value,
  });

  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 16,
      child: Row(
        children: [
          DecoratedBox(
            decoration: ShapeDecoration(color: color, shape: AppShape.circle),
            child: const SizedBox.square(dimension: 8),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DashboardText.label(context),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            value,
            maxLines: 1,
            style: middleFigure(context, AppTextStyle.caption1),
          ),
        ],
      ),
    );
  }
}

class _MemoryDetails extends StatefulWidget {
  const _MemoryDetails({required this.reading, required this.onClear});

  final ValueListenable<_Reading> reading;
  final Future<void> Function() onClear;

  @override
  State<_MemoryDetails> createState() => _MemoryDetailsState();
}

class _MemoryDetailsState extends State<_MemoryDetails> {
  var _clearing = false;

  Future<void> _clear() async {
    if (_clearing) {
      return;
    }
    setState(() => _clearing = true);
    try {
      await widget.onClear();
    } catch (error) {
      commonPrint.log('clear memory error: $error');
    } finally {
      if (mounted) {
        setState(() => _clearing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = currentAppLocalizations;
    return AlertDialog(
      title: appLocalizations.memoryInfo,
      actions: [
        TextButton(
          onPressed: _clearing ? null : _clear,
          child: Text(appLocalizations.memoryCleanup),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(appLocalizations.confirm),
        ),
      ],
      child: ValueListenableBuilder(
        valueListenable: widget.reading,
        builder: (context, reading, _) {
          final memory = reading.memory;
          final parts = <(String, int)>[
            (appLocalizations.memoryApp, ProcessInfo.currentRss),
            if (memory != null) ...[
              (appLocalizations.memoryTotal, memory.total),
              if (memory.footprint > 0)
                (appLocalizations.memoryFootprint, memory.footprint),
              (appLocalizations.memoryHeapObjects, memory.heapObjects),
              (appLocalizations.memoryHeapUnused, memory.heapUnused),
              (appLocalizations.memoryHeapIdle, memory.heapIdle),
              (appLocalizations.memoryStacks, memory.stacks),
              (appLocalizations.memoryMetadata, memory.metadata),
              (appLocalizations.memoryGC, memory.gc),
              (appLocalizations.memoryOther, memory.other),
              (appLocalizations.memoryHeapReleased, memory.heapReleased),
            ],
          ];
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (memory == null && reading.failed)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Text(
                      appLocalizations.memoryReadFailed,
                      style: DashboardText.label(
                        context,
                        color: context.colorScheme.error,
                      ),
                    ),
                  ),
                for (final (label, value) in parts)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DashboardText.rowTitle(context),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          dashboardTraffic(value),
                          style: DashboardText.figure(
                            context,
                            AppTextStyle.footnote,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
