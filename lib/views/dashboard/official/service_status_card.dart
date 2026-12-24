import 'dart:async';

import 'package:fl_clash/common/common.dart'
    hide AppShape, AppCorner, ColorExtension;
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/active_polling.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart'
    show ActivityIndicator, AppShape, AppTextStyle, Tooltip;

import 'card_shell.dart';
import 'layout.dart';
import 'middle_parts.dart';
import 'style.dart';

/// The dashboard's 服务状态 card. Both lines are measured while it is on
/// screen: the core's own round trip, and a request through the tunnel to the
/// probe URL the app delay-tests with.
class ServiceStatusCard extends ConsumerStatefulWidget {
  const ServiceStatusCard({super.key});

  @override
  ConsumerState<ServiceStatusCard> createState() => _ServiceStatusCardState();
}

class _ServiceStatusCardState extends ConsumerState<ServiceStatusCard>
    with WidgetsBindingObserver, ActivePollingMixin<ServiceStatusCard> {
  static const _pollInterval = Duration(seconds: 30);
  static const _probeTimeout = Duration(seconds: 8);

  var _core = const _Probe.pending();
  var _egress = const _Probe.pending();
  var _measuring = false;

  @override
  Duration get pollInterval => _pollInterval;

  @override
  Future<void> poll(PollGuard isCurrent) async {
    if (_measuring) {
      return;
    }
    _measuring = true;
    try {
      // Nothing to measure while the core is down: its API does not answer
      // and there is no tunnel for the probe URL to cross.
      final measuringCore =
          ref.read(coreStatusProvider) == CoreStatus.connected;
      final measuringEgress = ref.read(isStartProvider);
      final results = await Future.wait([
        if (measuringCore)
          _measureCore()
        else
          Future.value(const _Probe.idle()),
        if (measuringEgress)
          _measureEgress()
        else
          Future.value(const _Probe.idle()),
      ]);
      if (!isCurrent() || !mounted) {
        return;
      }
      setState(() {
        _core = results.first;
        _egress = results.last;
      });
    } finally {
      _measuring = false;
    }
  }

  Future<_Probe> _measureCore() async {
    final watch = Stopwatch()..start();
    try {
      final version = await ref
          .read(coreHandlerProvider)
          .getCoreVersion()
          .timeout(_probeTimeout);
      watch.stop();
      return version.isEmpty
          ? const _Probe.failed()
          : _Probe.of(watch.elapsedMilliseconds);
    } catch (_) {
      return const _Probe.failed();
    }
  }

  Future<_Probe> _measureEgress() async {
    final watch = Stopwatch()..start();
    try {
      await request.getTextResponseForUrl(defaultTestUrl);
      watch.stop();
      return _Probe.of(watch.elapsedMilliseconds);
    } catch (_) {
      return const _Probe.failed();
    }
  }

  void _recheck() {
    if (_measuring) {
      return;
    }
    setState(() {
      _core = const _Probe.pending();
      _egress = const _Probe.pending();
    });
    restartPolling();
  }

  @override
  Widget build(BuildContext context) {
    final mobile = !DashboardDensityScope.of(context).isDesktop;
    final coreLabel = currentAppLocalizations.core;
    final egressLabel = currentAppLocalizations.delayTest;
    return DashboardCard(
      onTap: _recheck,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: mobile ? MainAxisSize.min : MainAxisSize.max,
        children: [
          MiddleCardHeader(
            glyph: AppGlyphs.radar,
            title: '服务状态',
            trailing: [
              MiddleCardAction(
                glyph: AppGlyphs.bolt,
                tooltip: currentAppLocalizations.delayTest,
                onPressed: _recheck,
              ),
            ],
          ),
          if (mobile) const SizedBox(height: 12) else const Spacer(),
          _StatusRow(
            glyph: AppGlyphs.cpu,
            label: coreLabel,
            probe: _core,
            height: mobile ? 32 : 30,
          ),
          const SizedBox(height: 6),
          _StatusRow(
            glyph: AppGlyphs.speed,
            label: egressLabel,
            probe: _egress,
            height: mobile ? 32 : 30,
          ),
        ],
      ),
    );
  }
}

enum _ProbeState { pending, idle, done, failed }

/// One measurement: still running, nothing to measure, the milliseconds it
/// took, or a failure.
class _Probe {
  const _Probe.pending() : ms = null, state = _ProbeState.pending;

  const _Probe.idle() : ms = null, state = _ProbeState.idle;

  const _Probe.of(this.ms) : state = _ProbeState.done;

  const _Probe.failed() : ms = null, state = _ProbeState.failed;

  final int? ms;
  final _ProbeState state;

  bool get failed => state == _ProbeState.failed;

  bool get pending => state == _ProbeState.pending;
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.glyph,
    required this.label,
    required this.probe,
    required this.height,
  });

  final Glyph glyph;
  final String label;
  final _Probe probe;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = DashboardColors.of(context);
    final ms = probe.ms;
    final text = probe.pending ? null : (ms == null ? '—' : '$ms ms');
    return Semantics(
      label: label,
      value: text,
      child: Tooltip(
        message: text == null ? label : '$label · $text',
        child: MiddleBlock(
          padding: const EdgeInsetsDirectional.fromSTEB(6, 0, 10, 0),
          child: SizedBox(
            height: height,
            child: Row(
              children: [
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: colors.card,
                    shape: AppShape.circle,
                  ),
                  child: SizedBox.square(
                    dimension: 22,
                    child: Center(
                      child: GlyphIcon(
                        glyph,
                        size: 12,
                        color: probe.failed
                            ? context.colorScheme.error
                            : colors.ok,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DashboardText.label(context),
                  ),
                ),
                const SizedBox(width: 8),
                if (text == null)
                  const ActivityIndicator(size: 12)
                else
                  Text(
                    text,
                    maxLines: 1,
                    style: DashboardText.figure(
                      context,
                      AppTextStyle.subheadline,
                      color: probe.failed ? context.colorScheme.error : null,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
